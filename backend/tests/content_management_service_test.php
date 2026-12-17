<?php

declare(strict_types=1);

require dirname(__DIR__) . '/vendor/autoload.php';

use IsyaratQu\Services\CategoryService;
use IsyaratQu\Services\MaterialService;
use IsyaratQu\Services\MediaService;
use IsyaratQu\Services\ReferenceService;
use IsyaratQu\Support\MaterialContentSupport;

$pdo = require dirname(__DIR__) . '/config/database.php';
$adminQuery = $pdo->query(
    "SELECT u.id
     FROM users u
     INNER JOIN user_roles ur ON ur.user_id = u.id
     INNER JOIN roles r ON r.id = ur.role_id
     WHERE r.name = 'admin' AND u.account_status = 'active'
     ORDER BY u.id LIMIT 1"
);
$adminId = (int) $adminQuery->fetchColumn();
$learnerQuery = $pdo->query(
    "SELECT u.id
     FROM users u
     INNER JOIN user_roles ur ON ur.user_id = u.id
     INNER JOIN roles r ON r.id = ur.role_id
     WHERE r.name = 'learner' AND u.account_status = 'active'
     ORDER BY u.id LIMIT 1"
);
$learnerId = (int) $learnerQuery->fetchColumn();

if ($adminId <= 0) {
    throw new RuntimeException('Admin aktif tidak ditemukan.');
}

$categoryId = 0;
$materialId = 0;
$mediaId = 0;
$referenceId = 0;
$mediaAbsolutePath = null;
$additionalMaterialIds = [];
$additionalMediaPaths = [];
$failure = null;

$assert = static function (bool $condition, string $message): void {
    if (!$condition) {
        throw new RuntimeException('FAIL: ' . $message);
    }
    echo "[PASS] $message\n";
};

try {
    echo "\n========================================\n";
    echo " CONTENT MANAGEMENT SERVICE TEST\n";
    echo "========================================\n\n";

    // Create a temporary category through the existing category service.
    $nonce = bin2hex(random_bytes(5));
    $categoryResponse = (new CategoryService($pdo))->createCategory([
        'name' => 'Kategori Content Test ' . $nonce,
        'slug' => 'content-test-' . $nonce,
        'description' => 'Temporary test category.',
        'parent_id' => null,
        'display_order' => 999,
    ], $adminId);
    $assert(($categoryResponse['_http_status'] ?? 0) === 201, 'Temporary category created.');
    $categoryId = (int) $categoryResponse['data']['category']['id'];

    $materialService = new MaterialService($pdo);
    $mediaService = new MediaService($pdo);
    $referenceService = new ReferenceService($pdo);
    $createCategoryMaterial = static function (
        int $categoryId,
        string $title,
        string $mediaType
    ) use ($pdo, $adminId, $nonce, &$additionalMaterialIds, &$additionalMediaPaths): int {
        $created = (new MaterialService($pdo))->createMaterial([
            'category_id' => $categoryId,
            'title' => $title . ' ' . $nonce,
            'arabic_text' => 'اُ',
            'description' => 'Konten sementara untuk pengujian kategori.',
            'instruction' => 'Amati media contoh sesuai materi.',
            'display_order' => 999,
        ], $adminId);
        if (($created['_http_status'] ?? 0) !== 201) {
            throw new RuntimeException('Tidak dapat membuat materi fixture kategori.');
        }

        $id = (int) $created['data']['material']['id'];
        $additionalMaterialIds[] = $id;
        $reference = (new ReferenceService($pdo))->createReference([
            'material_id' => $id,
            'source_title' => 'Rujukan Pengujian ' . $nonce,
            'page_number' => '1',
        ], $adminId);
        if (($reference['_http_status'] ?? 0) !== 201) {
            throw new RuntimeException('Tidak dapat membuat rujukan fixture kategori.');
        }

        $extension = $mediaType === 'video' ? 'mp4' : 'png';
        $directory = dirname(__DIR__) . '/storage/materials/' . $id;
        if (!is_dir($directory) && !mkdir($directory, 0750, true) && !is_dir($directory)) {
            throw new RuntimeException('Tidak dapat membuat direktori media fixture.');
        }
        $filename = bin2hex(random_bytes(16)) . '.' . $extension;
        $absolutePath = $directory . DIRECTORY_SEPARATOR . $filename;
        $bytes = $mediaType === 'video'
            ? "\x00\x00\x00\x18ftypisom\x00\x00\x02\x00isomiso2"
            : base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/WQAAAABJRU5ErkJggg==', true);
        if (!is_string($bytes) || file_put_contents($absolutePath, $bytes) === false) {
            throw new RuntimeException('Tidak dapat membuat file media fixture.');
        }
        $additionalMediaPaths[] = $absolutePath;
        $insert = $pdo->prepare(
            'INSERT INTO material_media
                (material_id, media_type, file_path, caption, alt_text, display_order, is_primary)
             VALUES (:material_id, :media_type, :file_path, :caption, :alt_text, 1, :is_primary)'
        );
        $insert->execute([
            'material_id' => $id,
            'media_type' => $mediaType,
            'file_path' => 'materials/' . $id . '/' . $filename,
            'caption' => $filename,
            'alt_text' => 'Fixture test',
            'is_primary' => $mediaType === 'image' ? 1 : 0,
        ]);
        MaterialContentSupport::markContentChanged($pdo, $id);

        return $id;
    };

    // A material remains unavailable until all required records are present.
    $materialResponse = $materialService->createMaterial([
        'category_id' => $categoryId,
        'title' => 'Materi Uji ' . $nonce,
        'arabic_text' => 'ا',
        'description' => 'Materi sementara untuk pengujian layanan.',
        'instruction' => 'Perhatikan contoh gerakan isyarat.',
        'display_order' => 1,
    ], $adminId);
    $assert(($materialResponse['_http_status'] ?? 0) === 201, 'Material created.');
    $materialId = (int) $materialResponse['data']['material']['id'];
    $assert($materialResponse['data']['material']['publication_status'] === 'draft', 'New material starts as draft.');

    $learnerList = $materialService->getLearningMaterials();
    $learnerIds = array_column($learnerList['data']['materials'], 'id');
    $assert(!in_array($materialId, $learnerIds, true), 'Learner list hides draft material.');

    $adminDetail = $materialService->getAdminMaterialDetail($materialId);
    $assert(($adminDetail['_http_status'] ?? 0) === 200, 'Admin can read draft detail.');

    $incompleteFinalize = $materialService->finalizeMaterial($materialId, $adminId);
    $assert(($incompleteFinalize['_http_status'] ?? 0) === 422, 'Incomplete material cannot be finalized.');

    // Create a reference with a page number.
    $referenceResponse = $referenceService->createReference([
        'material_id' => $materialId,
        'source_title' => 'Referensi Pengujian IsyaratQu',
        'institution' => 'Tim Pengembang',
        'publication_year' => 2026,
        'page_number' => '12',
        'notes' => 'Referensi sementara.',
    ], $adminId);
    $assert(($referenceResponse['_http_status'] ?? 0) === 201, 'Reference created.');
    $referenceId = (int) $referenceResponse['data']['reference']['id'];

    // Create a real private 1x1 PNG fixture to test authenticated file resolution.
    $storageDirectory = dirname(__DIR__) . DIRECTORY_SEPARATOR . 'storage' . DIRECTORY_SEPARATOR . 'materials' . DIRECTORY_SEPARATOR . $materialId;
    if (!is_dir($storageDirectory) && !mkdir($storageDirectory, 0750, true) && !is_dir($storageDirectory)) {
        throw new RuntimeException('Could not create temporary private media directory.');
    }
    $filename = bin2hex(random_bytes(16)) . '.png';
    $relativePath = 'materials/' . $materialId . '/' . $filename;
    $mediaAbsolutePath = $storageDirectory . DIRECTORY_SEPARATOR . $filename;
    $pngBytes = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/WQAAAABJRU5ErkJggg==', true);
    if (!is_string($pngBytes) || file_put_contents($mediaAbsolutePath, $pngBytes) === false) {
        throw new RuntimeException('Could not create PNG test fixture.');
    }
    @chmod($mediaAbsolutePath, 0640);

    $mediaInsert = $pdo->prepare(
        "INSERT INTO material_media
            (material_id, media_type, file_path, caption, alt_text, display_order, is_primary)
         VALUES (:material_id, 'image', :file_path, 'Test image', 'Test image alt', 1, 1)"
    );
    $mediaInsert->execute(['material_id' => $materialId, 'file_path' => $relativePath]);
    $mediaId = (int) $pdo->lastInsertId();
    MaterialContentSupport::markContentChanged($pdo, $materialId);

    $adminMedia = $mediaService->getAdminMedia($materialId);
    $assert(($adminMedia['_http_status'] ?? 0) === 200 && $adminMedia['data']['total'] === 1, 'Admin media list returns uploaded media metadata.');
    $adminMaterials = $materialService->getAdminMaterials();
    $listedMaterial = array_values(array_filter(
        $adminMaterials['data']['materials'],
        static fn (array $item): bool => (int) $item['id'] === $materialId
    ))[0] ?? null;
    $assert(is_array($listedMaterial) && count($listedMaterial['media']) === 1, 'Admin material list includes authenticated media metadata.');
    $assert($listedMaterial['media_summary'][0]['media_type'] === 'image', 'Admin material list exposes media type summary.');

    $fileDescriptor = $mediaService->getFileForStreaming($mediaId, true);
    $assert(isset($fileDescriptor['_file_response']['path']) && is_file($fileDescriptor['_file_response']['path']), 'Admin file streaming descriptor resolves private media.');
    $adminTicketFile = $mediaService->getFileForSignedStreaming([
        'id' => $mediaId,
        'user_id' => $adminId,
        'admin' => 1,
    ]);
    $assert(isset($adminTicketFile['_file_response']), 'An active Admin can resolve a signed stream ticket for draft media.');
    if ($learnerId > 0) {
        $learnerTicketDenied = $mediaService->getFileForSignedStreaming([
            'id' => $mediaId,
            'user_id' => $learnerId,
            'admin' => 0,
        ]);
        $assert(($learnerTicketDenied['_http_status'] ?? 0) === 404, 'A signed learner ticket cannot resolve draft media.');
    }
    $learnerFileDenied = $mediaService->getFileForStreaming($mediaId, false);
    $assert(($learnerFileDenied['_http_status'] ?? 0) === 404, 'Learner cannot access media while material is draft.');

    $publishResponse = $materialService->finalizeMaterial($materialId, $adminId);
    $assert(($publishResponse['_http_status'] ?? 0) === 200, 'Complete material becomes available after finalization.');

    $learnerDetail = $materialService->getLearningMaterialDetail($materialId);
    $assert(($learnerDetail['_http_status'] ?? 0) === 200, 'Learner can read published material detail.');
    $assert(count($learnerDetail['data']['media']) === 1 && count($learnerDetail['data']['references']) === 1, 'Learner detail includes media and references.');

    $learnerMedia = $mediaService->getLearnerMedia($materialId);
    $assert(($learnerMedia['_http_status'] ?? 0) === 200, 'Learner can list published material media.');
    $learnerFile = $mediaService->getFileForStreaming($mediaId, false);
    $assert(isset($learnerFile['_file_response']), 'Learner can resolve media file after publication.');
    if ($learnerId > 0) {
        $learnerTicketFile = $mediaService->getFileForSignedStreaming([
            'id' => $mediaId,
            'user_id' => $learnerId,
            'admin' => 0,
        ]);
        $assert(isset($learnerTicketFile['_file_response']), 'An active Learner can resolve a signed stream ticket for published media.');
    }

    // Valid edits preserve availability; learner access follows availability.
    $beforeVersion = (int) $adminDetail['data']['material']['content_version'];
    $updateResponse = $materialService->updateMaterial([
        'material_id' => $materialId,
        'title' => 'Materi Uji Diperbarui ' . $nonce,
    ], $adminId);
    $assert(($updateResponse['_http_status'] ?? 0) === 200, 'Material content update succeeds.');
    $assert((int) $updateResponse['data']['content_version'] > $beforeVersion, 'Content version increments after content change.');
    $assert($updateResponse['data']['publication_status'] === 'published', 'A valid edit preserves material availability.');
    $disabled = $materialService->setAvailability($materialId, false, $adminId);
    $assert(($disabled['_http_status'] ?? 0) === 200, 'Admin can deactivate a complete material.');
    $hiddenAfterDisable = $materialService->getLearningMaterialDetail($materialId);
    $assert(($hiddenAfterDisable['_http_status'] ?? 0) === 404, 'Learner cannot access a deactivated material.');
    $enabled = $materialService->setAvailability($materialId, true, $adminId);
    $assert(($enabled['_http_status'] ?? 0) === 200, 'Admin can reactivate a complete material.');
    $visibleAfterEnable = $materialService->getLearningMaterialDetail($materialId);
    $assert(($visibleAfterEnable['_http_status'] ?? 0) === 200, 'Reactivated material returns to learner access.');

    $categoryIds = [];
    foreach (['kenali-huruf', 'kenali-harakat', 'gabungkan', 'baca-bertahap'] as $slug) {
        $categoryQuery = $pdo->prepare('SELECT id FROM categories WHERE slug = :slug LIMIT 1');
        $categoryQuery->execute(['slug' => $slug]);
        $categoryIds[$slug] = (int) $categoryQuery->fetchColumn();
        $assert($categoryIds[$slug] > 0, 'Official category exists: ' . $slug . '.');
    }

    $harakatVideoId = $createCategoryMaterial(
        $categoryIds['kenali-harakat'],
        'Uji Harakat Video',
        'video'
    );
    $assert(
        MaterialContentSupport::materialPublicationErrors($pdo, $harakatVideoId) === [],
        'Kenali Harakat accepts a stored MP4 as its required teaching media.'
    );
    $harakatVideoFinalize = $materialService->finalizeMaterial($harakatVideoId, $adminId);
    $assert(($harakatVideoFinalize['_http_status'] ?? 0) === 200, 'Kenali Harakat with MP4 finalizes successfully.');
    $harakatLearnerList = $materialService->getLearningMaterials($categoryIds['kenali-harakat']);
    $harakatLearnerIds = array_column($harakatLearnerList['data']['materials'], 'id');
    $assert(in_array($harakatVideoId, $harakatLearnerIds, true), 'Finalized MP4 Harakat material appears in the correct learner category.');
    $harakatVideoMedia = $mediaService->getLearnerMedia($harakatVideoId);
    $assert(
        ($harakatVideoMedia['_http_status'] ?? 0) === 200
            && ($harakatVideoMedia['data']['media'][0]['media_type'] ?? null) === 'video',
        'Learner media endpoint includes the published MP4 in its ordered response.'
    );
    $harakatVideoMediaId = (int) $harakatVideoMedia['data']['media'][0]['id'];
    $learnerVideoDescriptor = $mediaService->getFileForStreaming(
        $harakatVideoMediaId,
        false,
        0
    );
    $assert(
        ($learnerVideoDescriptor['_file_response']['mime'] ?? null) === 'video/mp4'
            && is_readable($learnerVideoDescriptor['_file_response']['path'] ?? ''),
        'Learner authorized streaming resolves the private MP4 with video/mp4 MIME.'
    );
    if ($learnerId > 0) {
        $signedVideoDescriptor = $mediaService->getFileForSignedStreaming([
            'id' => $harakatVideoMediaId,
            'user_id' => $learnerId,
            'admin' => 0,
        ]);
        $assert(
            ($signedVideoDescriptor['_file_response']['mime'] ?? null) === 'video/mp4',
            'Signed learner streaming resolves MP4 with the correct MIME type.'
        );
    }
    $materialService->setAvailability($harakatVideoId, false, $adminId);
    $hiddenHarakatVideo = $mediaService->getFileForStreaming(
        $harakatVideoMediaId,
        false,
        0
    );
    $assert(
        ($hiddenHarakatVideo['_http_status'] ?? 0) === 404,
        'Learner cannot stream a video after its material is withdrawn.'
    );
    if ($learnerId > 0) {
        $signedHiddenHarakatVideo = $mediaService->getFileForSignedStreaming([
            'id' => $harakatVideoMediaId,
            'user_id' => $learnerId,
            'admin' => 0,
        ]);
        $assert(
            ($signedHiddenHarakatVideo['_http_status'] ?? 0) === 404,
            'Signed learner stream access is revoked when the material is withdrawn.'
        );
    }
    $materialService->setAvailability($harakatVideoId, true, $adminId);

    $harakatImageId = $createCategoryMaterial(
        $categoryIds['kenali-harakat'],
        'Uji Harakat Gambar',
        'image'
    );
    $assert(
        $materialService->finalizeMaterial($harakatImageId, $adminId)['_http_status'] === 200,
        'Kenali Harakat with JPG/PNG media still finalizes successfully.'
    );

    $hurufVideoId = $createCategoryMaterial(
        $categoryIds['kenali-huruf'],
        'Uji Huruf Video Saja',
        'video'
    );
    $hurufErrors = MaterialContentSupport::materialPublicationErrors($pdo, $hurufVideoId);
    $assert(isset($hurufErrors['media']), 'Kenali Huruf still rejects video-only content without an image.');
    $assert(
        ($materialService->finalizeMaterial($hurufVideoId, $adminId)['_http_status'] ?? 0) === 422,
        'Incomplete Kenali Huruf material remains unavailable.'
    );

    foreach (['gabungkan', 'baca-bertahap'] as $slug) {
        $categoryImageId = $createCategoryMaterial(
            $categoryIds[$slug],
            'Uji Gambar ' . $slug,
            'image'
        );
        $assert(
            ($materialService->finalizeMaterial($categoryImageId, $adminId)['_http_status'] ?? 0) === 200,
            'Category ' . $slug . ' continues to accept JPG/PNG media.'
        );
    }

    echo "\nALL CONTENT MANAGEMENT SERVICE TESTS PASSED.\n";
} catch (Throwable $exception) {
    $failure = $exception;
    echo "\nTEST FAILED: " . $exception->getMessage() . "\n";
} finally {
    try {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        $pdo->beginTransaction();
        if ($materialId > 0) {
            foreach (['material_media', 'material_references'] as $table) {
                $delete = $pdo->prepare("DELETE FROM `$table` WHERE material_id = :material_id");
                $delete->execute(['material_id' => $materialId]);
            }
            $deleteLogs = $pdo->prepare(
                "DELETE FROM admin_activity_logs WHERE target_type = 'material' AND target_id = :id"
            );
            $deleteLogs->execute(['id' => $materialId]);
            $deleteMaterial = $pdo->prepare('DELETE FROM materials WHERE id = :id');
            $deleteMaterial->execute(['id' => $materialId]);
        }
        foreach ($additionalMaterialIds as $additionalMaterialId) {
            foreach (['material_media', 'material_references'] as $table) {
                $delete = $pdo->prepare("DELETE FROM `$table` WHERE material_id = :material_id");
                $delete->execute(['material_id' => $additionalMaterialId]);
            }
            $deleteLogs = $pdo->prepare(
                "DELETE FROM admin_activity_logs WHERE target_type = 'material' AND target_id = :id"
            );
            $deleteLogs->execute(['id' => $additionalMaterialId]);
            $deleteMaterial = $pdo->prepare('DELETE FROM materials WHERE id = :id');
            $deleteMaterial->execute(['id' => $additionalMaterialId]);
        }
        if ($categoryId > 0) {
            $deleteCategoryLogs = $pdo->prepare(
                "DELETE FROM admin_activity_logs WHERE target_type = 'category' AND target_id = :id"
            );
            $deleteCategoryLogs->execute(['id' => $categoryId]);
            $deleteCategory = $pdo->prepare('DELETE FROM categories WHERE id = :id');
            $deleteCategory->execute(['id' => $categoryId]);
        }
        $pdo->commit();

        if (is_string($mediaAbsolutePath) && is_file($mediaAbsolutePath)) {
            @unlink($mediaAbsolutePath);
        }
        foreach ($additionalMediaPaths as $additionalMediaPath) {
            if (is_file($additionalMediaPath)) {
                @unlink($additionalMediaPath);
            }
        }
        if ($materialId > 0) {
            $directory = dirname(__DIR__) . DIRECTORY_SEPARATOR . 'storage' . DIRECTORY_SEPARATOR . 'materials' . DIRECTORY_SEPARATOR . $materialId;
            if (is_dir($directory)) {
                @rmdir($directory);
            }
        }
        foreach ($additionalMaterialIds as $additionalMaterialId) {
            $directory = dirname(__DIR__) . DIRECTORY_SEPARATOR . 'storage' . DIRECTORY_SEPARATOR . 'materials' . DIRECTORY_SEPARATOR . $additionalMaterialId;
            if (is_dir($directory)) {
                @rmdir($directory);
            }
        }
        echo "[CLEANUP] Temporary category, material, reference, media and logs removed.\n";
    } catch (Throwable $cleanupException) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        echo "[CLEANUP WARNING] " . $cleanupException->getMessage() . "\n";
        $failure ??= $cleanupException;
    }
}

if ($failure !== null) {
    exit(1);
}

echo "CONTENT MANAGEMENT TEST COMPLETED.\n";
