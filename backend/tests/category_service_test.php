<?php

declare(strict_types=1);

require dirname(__DIR__) . '/vendor/autoload.php';

use IsyaratQu\Services\CategoryService;

// Menghubungkan service dengan database.
$pdo = require dirname(__DIR__) . '/config/database.php';

$service = new CategoryService($pdo);

// Menyimpan ID data sementara untuk cleanup.
$categoryIds = [];
$materialIds = [];
$failure = null;

// Fungsi untuk memeriksa hasil pengujian.
$assert = static function (
    bool $condition,
    string $message
): void {
    if (!$condition) {
        throw new RuntimeException("FAIL: $message");
    }

    echo "[PASS] $message\n";
};

try {

    echo "\n====================================\n";
    echo " CATEGORY SERVICE FUNCTIONAL TEST\n";
    echo "====================================\n\n";

    // Mengambil Admin aktif dari database.
    $adminQuery = $pdo->query(
        "SELECT u.id
         FROM users u
         INNER JOIN user_roles ur ON ur.user_id = u.id
         INNER JOIN roles r ON r.id = ur.role_id
         WHERE r.name = 'admin'
         AND u.account_status = 'active'
         ORDER BY u.id
         LIMIT 1"
    );

    $adminId = (int) $adminQuery->fetchColumn();

    $assert($adminId > 0, 'Admin aktif ditemukan.');

    // Membuat identitas unik untuk data pengujian.
    $nonce = bin2hex(random_bytes(6));

    $parentSlug = "test-parent-$nonce";
    $childSlug = "test-child-$nonce";

    // =====================================
    // 1. GET LEARNING CATEGORIES
    // =====================================

    $learningResponse = $service->getLearningCategories();

    $assert(
        $learningResponse['_http_status'] === 200 &&
        $learningResponse['success'] === true,
        'GET learning categories berhasil.'
    );

    // =====================================
    // 2. GET ADMIN CATEGORIES
    // =====================================

    $adminResponse = $service->getAdminCategories();

    $assert(
        $adminResponse['_http_status'] === 200 &&
        $adminResponse['success'] === true,
        'GET admin categories berhasil.'
    );

    // =====================================
    // 3. CREATE PARENT CATEGORY
    // =====================================

    $parentResponse = $service->createCategory([
        'name' => 'Kategori Uji Parent',
        'slug' => $parentSlug,
        'description' => 'Kategori sementara untuk pengujian.',
        'parent_id' => null,
        'display_order' => 1,
    ], $adminId);

    $assert(
        $parentResponse['_http_status'] === 201,
        'Pembuatan kategori berhasil.'
    );

    $parentId = (int) $parentResponse['data']['category']['id'];

    $categoryIds[] = $parentId;

    // =====================================
    // 4. CREATE CHILD CATEGORY
    // =====================================

    $childResponse = $service->createCategory([
        'name' => 'Kategori Uji Child',
        'slug' => $childSlug,
        'description' => 'Subkategori sementara.',
        'parent_id' => $parentId,
        'display_order' => 2,
    ], $adminId);

    $assert(
        $childResponse['_http_status'] === 201,
        'Pembuatan subkategori berhasil.'
    );

    $childId = (int) $childResponse['data']['category']['id'];

    $categoryIds[] = $childId;

    // =====================================
    // 5. DUPLICATE SLUG
    // =====================================

    $duplicateResponse = $service->createCategory([
        'name' => 'Kategori Duplikat',
        'slug' => $parentSlug,
        'description' => null,
        'parent_id' => null,
        'display_order' => 3,
    ], $adminId);

    $assert(
        $duplicateResponse['_http_status'] === 409,
        'Slug duplikat berhasil ditolak.'
    );

    // =====================================
    // 6. INVALID PARENT
    // =====================================

    $invalidParentResponse = $service->createCategory([
        'name' => 'Kategori Parent Tidak Valid',
        'slug' => "test-invalid-$nonce",
        'description' => null,
        'parent_id' => 2147483647,
        'display_order' => 4,
    ], $adminId);

    $assert(
        $invalidParentResponse['_http_status'] === 422,
        'Parent yang tidak tersedia berhasil ditolak.'
    );

    // =====================================
    // 7. DUPLICATE SLUG ON UPDATE
    // =====================================

    $duplicateUpdateResponse = $service->updateCategory([
        'category_id' => $childId,
        'name' => 'Kategori Uji Child',
        'slug' => $parentSlug,
        'description' => null,
        'parent_id' => $parentId,
        'display_order' => 2,
    ], $adminId);

    $assert(
        $duplicateUpdateResponse['_http_status'] === 409,
        'Slug duplikat saat update berhasil ditolak.'
    );

    // =====================================
    // 8. CIRCULAR PARENT
    // =====================================

    $circularResponse = $service->updateCategory([
        'category_id' => $parentId,
        'name' => 'Kategori Uji Parent',
        'slug' => $parentSlug,
        'description' => 'Pengujian hubungan melingkar.',
        'parent_id' => $childId,
        'display_order' => 1,
    ], $adminId);

    $assert(
        $circularResponse['_http_status'] === 422,
        'Hubungan kategori melingkar berhasil ditolak.'
    );

    // =====================================
    // 9. VALID UPDATE
    // =====================================

    $updateResponse = $service->updateCategory([
        'category_id' => $childId,
        'name' => 'Kategori Uji Child Updated',
        'slug' => $childSlug,
        'description' => 'Kategori berhasil diperbarui.',
        'parent_id' => $parentId,
        'display_order' => 3,
    ], $adminId);

    $assert(
        $updateResponse['_http_status'] === 200,
        'Pembaruan kategori berhasil.'
    );

    // =====================================
    // 10. TEST MATERIAL COUNTS
    // =====================================

    $materialStatement = $pdo->prepare(
        "INSERT INTO materials (
            category_id,
            created_by,
            title,
            publication_status
        ) VALUES (
            :category_id,
            :created_by,
            :title,
            :publication_status
        )"
    );

    $statuses = [
        'published',
        'draft',
        'withdrawn',
    ];

    foreach ($statuses as $status) {

        $materialStatement->execute([
            'category_id' => $parentId,
            'created_by' => $adminId,
            'title' => "Materi Uji $status $nonce",
            'publication_status' => $status,
        ]);

        $materialIds[] = (int) $pdo->lastInsertId();
    }

    // Menguji jumlah materi untuk Learner.
    $learningResponse = $service->getLearningCategories();

    $parentLearning = null;

    foreach ($learningResponse['data']['categories'] as $category) {
        if ($category['id'] === $parentId) {
            $parentLearning = $category;
            break;
        }
    }

    $assert(
        $parentLearning !== null &&
        $parentLearning['published_material_count'] === 1,
        'Learner hanya menghitung materi published.'
    );

    // Menguji jumlah materi untuk Admin.
    $adminResponse = $service->getAdminCategories();

    $parentAdmin = null;

    foreach ($adminResponse['data']['categories'] as $category) {
        if ($category['id'] === $parentId) {
            $parentAdmin = $category;
            break;
        }
    }

    $assert(
        $parentAdmin !== null &&
        $parentAdmin['draft_material_count'] === 1 &&
        $parentAdmin['published_material_count'] === 1 &&
        $parentAdmin['withdrawn_material_count'] === 1,
        'Admin mendapatkan jumlah materi setiap status dengan benar.'
    );

    // Memeriksa pencatatan aktivitas Admin.
    $logQuery = $pdo->prepare(
        "SELECT COUNT(*)
         FROM admin_activity_logs
         WHERE admin_id = :admin_id
         AND target_type = 'category'
         AND target_id IN (:parent_id, :child_id)"
    );

    $logQuery->execute([
        'admin_id' => $adminId,
        'parent_id' => $parentId,
        'child_id' => $childId,
    ]);

    $logCount = (int) $logQuery->fetchColumn();

    $assert(
        $logCount >= 3,
        'Aktivitas pembuatan dan perubahan kategori tercatat.'
    );

    echo "\nSELURUH PENGUJIAN BERHASIL!\n";

} catch (Throwable $exception) {

    $failure = $exception;

    echo "\nPENGUJIAN GAGAL!\n";
    echo $exception->getMessage() . "\n";

} finally {

    // Membersihkan hanya data yang dibuat oleh pengujian.
    try {

        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }

        $pdo->beginTransaction();

        if (!empty($materialIds)) {

            $placeholders = implode(
                ',',
                array_fill(0, count($materialIds), '?')
            );

            $deleteMaterials = $pdo->prepare(
                "DELETE FROM materials WHERE id IN ($placeholders)"
            );

            $deleteMaterials->execute($materialIds);
        }

        if (!empty($categoryIds)) {

            $placeholders = implode(
                ',',
                array_fill(0, count($categoryIds), '?')
            );

            // Hanya menghapus log yang dibuat untuk kategori uji.
            $deleteLogs = $pdo->prepare(
                "DELETE FROM admin_activity_logs
                 WHERE target_type = 'category'
                 AND target_id IN ($placeholders)"
            );

            $deleteLogs->execute($categoryIds);

            // Menghapus child terlebih dahulu.
            foreach (array_reverse($categoryIds) as $categoryId) {

                $deleteCategory = $pdo->prepare(
                    'DELETE FROM categories WHERE id = :id'
                );

                $deleteCategory->execute([
                    'id' => $categoryId,
                ]);
            }
        }

        $pdo->commit();

        echo "\n[CLEANUP] Data sementara berhasil dibersihkan.\n";

    } catch (Throwable $cleanupException) {

        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }

        echo "\n[CLEANUP WARNING] ";
        echo $cleanupException->getMessage() . "\n";

        $failure ??= $cleanupException;
    }
}

if ($failure !== null) {
    exit(1);
}

echo "\n====================================\n";
echo " CATEGORY SERVICE TEST COMPLETED\n";
echo "====================================\n";