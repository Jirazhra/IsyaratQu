<?php

declare(strict_types=1);

require dirname(__DIR__) . '/vendor/autoload.php';

use IsyaratQu\Services\LearningService;
use IsyaratQu\Services\MediaService;
use IsyaratQu\Services\QuizAttemptService;
use IsyaratQu\Services\QuizManagementService;

$pdo = require dirname(__DIR__) . '/config/database.php';

$adminQuery = $pdo->query(
    "SELECT u.id
     FROM users u
     INNER JOIN user_roles ur ON ur.user_id = u.id
     INNER JOIN roles r ON r.id = ur.role_id
     WHERE r.name = 'admin' AND u.account_status = 'active'
     ORDER BY u.id ASC LIMIT 1"
);
$adminId = (int) $adminQuery->fetchColumn();
if ($adminId <= 0) {
    throw new RuntimeException('Admin aktif tidak ditemukan.');
}

$learnerRoleId = (int) $pdo->query(
    "SELECT id FROM roles WHERE name = 'learner' LIMIT 1"
)->fetchColumn();
if ($learnerRoleId <= 0) {
    throw new RuntimeException('Role learner tidak ditemukan.');
}

$nonce = bin2hex(random_bytes(5));
$learnerId = 0;
$categoryId = 0;
$materialId = 0;
$quizId = 0;
$versionOneId = 0;
$versionTwoId = 0;
$attemptId = 0;
$practiceSessionId = 0;
$mediaId = 0;
$mediaAbsolutePath = null;
$questionIds = [];
$failure = null;

$assert = static function (bool $condition, string $message): void {
    if (!$condition) {
        throw new RuntimeException('FAIL: ' . $message);
    }
    echo "[PASS] $message\n";
};

try {
    echo "\n========================================\n";
    echo " LEARNING & QUIZ BATCH 7 TEST\n";
    echo "========================================\n\n";

    // Create one temporary Learner account used only by this test.
    $createLearner = $pdo->prepare(
        'INSERT INTO users (username, password_hash, display_name, account_status)
         VALUES (:username, :password_hash, :display_name, \'active\')'
    );
    $createLearner->execute([
        'username' => 'batch7_' . $nonce,
        'password_hash' => password_hash(bin2hex(random_bytes(16)), PASSWORD_DEFAULT),
        'display_name' => 'Learner Batch 7 Test',
    ]);
    $learnerId = (int) $pdo->lastInsertId();

    $assignRole = $pdo->prepare(
        'INSERT INTO user_roles (user_id, role_id) VALUES (:user_id, :role_id)'
    );
    $assignRole->execute([
        'user_id' => $learnerId,
        'role_id' => $learnerRoleId,
    ]);

    // Create temporary published material for progress and practice tests.
    $createCategory = $pdo->prepare(
        'INSERT INTO categories (name, slug, description, display_order)
         VALUES (:name, :slug, :description, 999)'
    );
    $createCategory->execute([
        'name' => 'Batch 7 Test ' . $nonce,
        'slug' => 'batch-7-test-' . $nonce,
        'description' => 'Kategori sementara untuk pengujian otomatis.',
    ]);
    $categoryId = (int) $pdo->lastInsertId();

    $createMaterial = $pdo->prepare(
        "INSERT INTO materials
            (category_id, created_by, title, arabic_text, description, instruction, display_order, publication_status, published_at)
         VALUES
            (:category_id, :created_by, 'Materi Batch 7 Test', 'ا', 'Materi uji sementara.', 'Amati contoh isyarat.', 1, 'published', CURRENT_TIMESTAMP)"
    );
    $createMaterial->execute([
        'category_id' => $categoryId,
        'created_by' => $adminId,
    ]);
    $materialId = (int) $pdo->lastInsertId();

    // Create a private image used by one quiz option.
    $storageDirectory = dirname(__DIR__) . DIRECTORY_SEPARATOR . 'storage' . DIRECTORY_SEPARATOR . 'materials' . DIRECTORY_SEPARATOR . $materialId;
    if (!is_dir($storageDirectory) && !mkdir($storageDirectory, 0750, true) && !is_dir($storageDirectory)) {
        throw new RuntimeException('Could not create temporary media directory.');
    }
    $mediaFilename = bin2hex(random_bytes(16)) . '.png';
    $mediaRelativePath = 'materials/' . $materialId . '/' . $mediaFilename;
    $mediaAbsolutePath = $storageDirectory . DIRECTORY_SEPARATOR . $mediaFilename;
    $pngBytes = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/WQAAAABJRU5ErkJggg==', true);
    if (!is_string($pngBytes) || file_put_contents($mediaAbsolutePath, $pngBytes) === false) {
        throw new RuntimeException('Could not create temporary quiz image.');
    }
    @chmod($mediaAbsolutePath, 0640);
    $insertMedia = $pdo->prepare(
        "INSERT INTO material_media
            (material_id, media_type, file_path, caption, alt_text, display_order, is_primary)
         VALUES (:material_id, 'image', :file_path, 'Gambar kuis uji', 'Gambar opsi kuis', 1, 1)"
    );
    $insertMedia->execute([
        'material_id' => $materialId,
        'file_path' => $mediaRelativePath,
    ]);
    $mediaId = (int) $pdo->lastInsertId();

    $learningService = new LearningService($pdo);
    $quizService = new QuizManagementService($pdo);
    $attemptService = new QuizAttemptService($pdo);

    // A newly published material is not marked complete merely by viewing its progress.
    $initialProgress = $learningService->getMaterialProgress($learnerId, $materialId);
    $assert(($initialProgress['data']['materials'][0]['progress_status'] ?? null) === 'not_started', 'New material begins as not_started.');

    $opened = $learningService->openMaterial($learnerId, $materialId);
    $assert(($opened['data']['material']['progress_status'] ?? null) === 'in_progress', 'Opening material records in_progress, not completed.');

    $completed = $learningService->completeMaterial($learnerId, $materialId);
    $assert(($completed['data']['material']['progress_status'] ?? null) === 'completed', 'Learner can explicitly mark material completed.');

    $reopened = $learningService->openMaterial($learnerId, $materialId);
    $assert(($reopened['data']['material']['progress_status'] ?? null) === 'completed', 'Reopening completed material does not downgrade progress.');

    // Practice sessions are activity records only; no camera accuracy score is produced.
    $practiceStart = $learningService->startPracticeSession($learnerId, [
        'material_id' => $materialId,
        'practice_type' => 'camera',
    ]);
    $assert(($practiceStart['_http_status'] ?? 0) === 201, 'Camera practice session starts.');
    $practiceSessionId = (int) $practiceStart['data']['session']['session_id'];
    $assert(($practiceStart['data']['session']['assessment_status'] ?? null) === 'not_assessed', 'Camera practice is not given an accuracy score.');

    $otherUserCannotEnd = $learningService->endPracticeSession($adminId, $practiceSessionId);
    $assert(($otherUserCannotEnd['_http_status'] ?? 0) === 404, 'Another account cannot end the Learner practice session.');

    $practiceEnd = $learningService->endPracticeSession($learnerId, $practiceSessionId);
    $assert(($practiceEnd['_http_status'] ?? 0) === 200, 'Learner can end their own practice session.');
    $assert(($practiceEnd['data']['session']['assessment_status'] ?? null) === 'not_assessed', 'Ended camera practice remains not_assessed.');

    // Create quiz and its first draft version.
    $quizCreated = $quizService->createQuiz([
        'category_id' => $categoryId,
        'title' => 'Kuis Batch 7 ' . $nonce,
        'description' => 'Kuis sementara untuk pengujian layanan.',
    ], $adminId);
    $assert(($quizCreated['_http_status'] ?? 0) === 201, 'Admin creates quiz and first draft version.');
    $quizId = (int) $quizCreated['data']['quiz_id'];
    $versionOneId = (int) $quizCreated['data']['quiz_version_id'];

    $incompleteFinalize = $quizService->finalizeVersion($versionOneId, $adminId);
    $assert(($incompleteFinalize['_http_status'] ?? 0) === 422, 'Backend rejects a quiz without questions.');

    $questionPayload = static function (int $versionId, int $materialId, string $text, int $order, ?int $optionMediaId = null): array {
        return [
            'quiz_version_id' => $versionId,
            'material_id' => $materialId,
            'media_id' => null,
            'question_text' => $text,
            'explanation' => 'Pembahasan uji untuk pertanyaan ini.',
            'display_order' => $order,
            'options' => [
                ['option_text' => 'Pilihan benar', 'media_id' => $optionMediaId, 'is_correct' => true, 'display_order' => 1],
                ['option_text' => 'Pilihan salah', 'media_id' => null, 'is_correct' => false, 'display_order' => 2],
            ],
        ];
    };

    $questionOne = $quizService->createQuestion(
        $questionPayload($versionOneId, $materialId, 'Pertanyaan pertama Batch 7?', 1, $mediaId),
        $adminId
    );
    $assert(($questionOne['_http_status'] ?? 0) === 201, 'Admin creates first single-choice question.');
    $questionIds[] = (int) $questionOne['data']['question_id'];

    $invalidQuestion = $questionPayload($versionOneId, $materialId, 'Pertanyaan dengan dua kunci?', 2);
    $invalidQuestion['options'][1]['is_correct'] = true;
    $invalidResponse = $quizService->createQuestion($invalidQuestion, $adminId);
    $assert(($invalidResponse['_http_status'] ?? 0) === 422, 'Backend rejects a question with two correct options.');

    $questionTwo = $quizService->createQuestion(
        $questionPayload($versionOneId, $materialId, 'Pertanyaan kedua Batch 7?', 2),
        $adminId
    );
    $assert(($questionTwo['_http_status'] ?? 0) === 201, 'Admin creates second question.');
    $questionIds[] = (int) $questionTwo['data']['question_id'];

    $publishOne = $quizService->finalizeVersion($versionOneId, $adminId);
    $assert(($publishOne['_http_status'] ?? 0) === 200, 'A valid quiz version is available after finalization.');

    $learnerDetail = $quizService->getLearnerQuizDetail($quizId);
    $assert(($learnerDetail['_http_status'] ?? 0) === 200, 'Learner can read a published quiz.');
    $assert(!array_key_exists('is_correct', $learnerDetail['data']['questions'][0]['options'][0]), 'Learner quiz response does not reveal answer keys.');
    $assert(!array_key_exists('explanation', $learnerDetail['data']['questions'][0]), 'Learner quiz response hides explanations before submission.');

    $attemptStart = $attemptService->startAttempt($learnerId, $quizId);
    $assert(($attemptStart['_http_status'] ?? 0) === 201, 'Learner can start a published quiz attempt.');
    $attemptId = (int) $attemptStart['data']['attempt']['attempt_id'];
    $assert(!array_key_exists('is_correct', $attemptStart['data']['questions'][0]['options'][0]), 'Attempt questions do not expose answer keys.');

    $correctOptionQuery = $pdo->prepare(
        'SELECT id FROM question_options WHERE question_id = :question_id AND is_correct = 1 LIMIT 1'
    );
    $correctOptionQuery->execute(['question_id' => $questionIds[0]]);
    $correctOptionId = (int) $correctOptionQuery->fetchColumn();
    $wrongOptionQuery = $pdo->prepare(
        'SELECT id FROM question_options WHERE question_id = :question_id AND is_correct = 0 LIMIT 1'
    );
    $wrongOptionQuery->execute(['question_id' => $questionIds[0]]);
    $wrongOptionId = (int) $wrongOptionQuery->fetchColumn();

    $saveWrong = $attemptService->saveAnswer($learnerId, [
        'attempt_id' => $attemptId,
        'question_id' => $questionIds[0],
        'selected_option_id' => $wrongOptionId,
    ]);
    $assert(($saveWrong['_http_status'] ?? 0) === 200, 'Learner can save an answer.');

    $saveCorrect = $attemptService->saveAnswer($learnerId, [
        'attempt_id' => $attemptId,
        'question_id' => $questionIds[0],
        'selected_option_id' => $correctOptionId,
    ]);
    $assert(($saveCorrect['_http_status'] ?? 0) === 200, 'Learner can revise an answer before submission.');

    $foreignAttempt = $attemptService->getAttemptDetail($adminId, $attemptId);
    $assert(($foreignAttempt['_http_status'] ?? 0) === 404, 'Another account cannot read the Learner attempt.');

    $submitted = $attemptService->submitAttempt($learnerId, $attemptId);
    $assert(($submitted['_http_status'] ?? 0) === 200, 'Learner can submit the attempt.');
    $assert(($submitted['data']['attempt']['attempt_status'] ?? null) === 'completed', 'Submitted attempt is marked completed.');
    $assert((int) $submitted['data']['attempt']['correct_answers'] === 1, 'Backend calculates the correct answer count from database keys.');
    $assert((int) $submitted['data']['attempt']['total_questions'] === 2, 'Attempt total is derived from published questions.');
    $assert((float) $submitted['data']['attempt']['score'] === 50.0, 'Unanswered questions count as incorrect in the final score.');
    $assert(array_key_exists('explanation', $submitted['data']['questions'][0]), 'Explanation is available after submission.');

    $attemptAgain = $attemptService->startAttempt($learnerId, $quizId);
    $assert(($attemptAgain['_http_status'] ?? 0) === 201, 'Learner can repeat the quiz.');
    $assert((int) $attemptAgain['data']['attempt']['attempt_number'] === 2, 'Repeated attempt receives the next attempt number.');
    $secondAttemptId = (int) $attemptAgain['data']['attempt']['attempt_id'];
    $abandoned = $attemptService->abandonAttempt($learnerId, $secondAttemptId);
    $assert(($abandoned['_http_status'] ?? 0) === 200, 'Learner can mark an unfinished attempt as abandoned.');

    // Create a new version from the published one; the previous attempt must remain unchanged.
    $versionTwo = $quizService->createVersion([
        'quiz_id' => $quizId,
        'copy_from_version_id' => $versionOneId,
    ], $adminId);
    $assert(($versionTwo['_http_status'] ?? 0) === 201, 'Admin can create a new draft version from the published version.');
    $versionTwoId = (int) $versionTwo['data']['quiz_version_id'];

    $adminDetail = $quizService->getAdminQuizDetail($quizId);
    $versionTwoQuestions = [];
    foreach ($adminDetail['data']['versions'] as $version) {
        if ((int) $version['id'] === $versionTwoId) {
            $versionTwoQuestions = $version['questions'];
            break;
        }
    }
    $assert(count($versionTwoQuestions) === 2, 'New version copies the previous version questions.');

    $copiedQuestionId = (int) $versionTwoQuestions[0]['id'];
    $updateQuestionPayload = $questionPayload(
        $versionTwoId,
        $materialId,
        'Pertanyaan versi kedua Batch 7?',
        1,
        $mediaId
    );
    $updateQuestionPayload['question_id'] = $copiedQuestionId;
    $updatedQuestion = $quizService->updateQuestion($updateQuestionPayload, $adminId);
    $assert(($updatedQuestion['_http_status'] ?? 0) === 200, 'Admin can update a question inside a draft version.');

    $publishTwo = $quizService->finalizeVersion($versionTwoId, $adminId);
    $assert(($publishTwo['_http_status'] ?? 0) === 200, 'New complete version becomes available after finalization.');

    $oldAttemptDetail = $attemptService->getAttemptDetail($learnerId, $attemptId);
    $assert(
        ($oldAttemptDetail['data']['questions'][0]['question_text'] ?? null) === 'Pertanyaan pertama Batch 7?',
        'Publishing a new version does not change questions in an earlier attempt.'
    );

    $progress = $learningService->getProgress($learnerId);
    $assert(($progress['_http_status'] ?? 0) === 200, 'Learner progress summary returns material, quiz, and practice sections.');
    $assert(isset($progress['data']['materials'], $progress['data']['quizzes'], $progress['data']['practice']), 'Progress keeps learning, quiz, and practice activity separate.');

    $adminReport = $learningService->getAdminUserProgress($learnerId);
    $assert(($adminReport['data']['user']['id'] ?? 0) === $learnerId, 'Admin can retrieve an individual Learner progress report.');

    $permissions = require dirname(__DIR__) . '/config/permissions.php';
    $assert(($permissions['GET /api/learning/progress'] ?? []) === ['learner'], 'Learner progress endpoint is restricted to Learner role.');
    $assert(($permissions['POST /api/admin/questions'] ?? []) === ['admin'], 'Quiz authoring endpoint is restricted to Admin role.');
    $assert(($permissions['POST /api/admin/quiz-versions/finalize'] ?? []) === ['admin'], 'Quiz finalization endpoint is restricted to Admin role.');

    // Withdrawal hides new learning access but does not delete the user's history.
    $withdrawMaterial = $pdo->prepare("UPDATE materials SET publication_status = 'withdrawn' WHERE id = :material_id");
    $withdrawMaterial->execute(['material_id' => $materialId]);
    $withdrawnProgress = $learningService->getMaterialProgress($learnerId, $materialId);
    $assert(($withdrawnProgress['data']['materials'][0]['publication_status'] ?? null) === 'withdrawn', 'Progress history remains visible after material withdrawal.');
    $withdrawnPracticeHistory = $learningService->getPracticeSessions($learnerId, $materialId);
    $assert((int) ($withdrawnPracticeHistory['data']['total'] ?? 0) === 1, 'Practice history remains available after material withdrawal.');
    $quizMedia = (new MediaService($pdo))->getFileForStreaming($mediaId, false, $learnerId);
    $assert(isset($quizMedia['_file_response']['path']), 'Published quiz can still load its image after the source material is withdrawn.');

    echo "\nALL BATCH 7 SERVICE TESTS PASSED.\n";
} catch (Throwable $exception) {
    $failure = $exception;
} finally {
    // Remove only rows created by this test, preserving user and learning data.
    if ($learnerId > 0) {
        $deleteAnswers = $pdo->prepare('DELETE FROM quiz_attempt_answers WHERE attempt_id IN (SELECT id FROM quiz_attempts WHERE user_id = :user_id)');
        $deleteAnswers->execute(['user_id' => $learnerId]);
        $deleteAttempts = $pdo->prepare('DELETE FROM quiz_attempts WHERE user_id = :user_id');
        $deleteAttempts->execute(['user_id' => $learnerId]);
        $deletePractice = $pdo->prepare('DELETE FROM practice_sessions WHERE user_id = :user_id');
        $deletePractice->execute(['user_id' => $learnerId]);
        $deleteProgress = $pdo->prepare('DELETE FROM user_material_progress WHERE user_id = :user_id');
        $deleteProgress->execute(['user_id' => $learnerId]);
    }
    if ($quizId > 0) {
        $deleteLogs = $pdo->prepare(
            "DELETE FROM admin_activity_logs
             WHERE admin_id = :admin_id
               AND (
                    (target_type = 'quiz' AND target_id = :quiz_id)
                    OR (target_type = 'quiz_version' AND target_id IN (
                        SELECT id FROM quiz_versions WHERE quiz_id = :version_quiz_id
                    ))
                    OR (target_type = 'question' AND target_id IN (
                        SELECT id FROM questions WHERE quiz_version_id IN (
                            SELECT id FROM quiz_versions WHERE quiz_id = :question_quiz_id
                        )
                    ))
               )"
        );
        $deleteLogs->execute([
            'admin_id' => $adminId,
            'quiz_id' => $quizId,
            'version_quiz_id' => $quizId,
            'question_quiz_id' => $quizId,
        ]);
    }
    if ($versionTwoId > 0) {
        $deleteOptions = $pdo->prepare(
            'DELETE qo FROM question_options qo
             INNER JOIN questions q ON q.id = qo.question_id
             WHERE q.quiz_version_id = :version_id'
        );
        $deleteOptions->execute(['version_id' => $versionTwoId]);
        $deleteQuestions = $pdo->prepare('DELETE FROM questions WHERE quiz_version_id = :version_id');
        $deleteQuestions->execute(['version_id' => $versionTwoId]);
    }
    if ($versionOneId > 0) {
        $deleteOptions = $pdo->prepare(
            'DELETE qo FROM question_options qo
             INNER JOIN questions q ON q.id = qo.question_id
             WHERE q.quiz_version_id = :version_id'
        );
        $deleteOptions->execute(['version_id' => $versionOneId]);
        $deleteQuestions = $pdo->prepare('DELETE FROM questions WHERE quiz_version_id = :version_id');
        $deleteQuestions->execute(['version_id' => $versionOneId]);
    }
    if ($quizId > 0) {
        $deleteVersions = $pdo->prepare('DELETE FROM quiz_versions WHERE quiz_id = :quiz_id');
        $deleteVersions->execute(['quiz_id' => $quizId]);
        $deleteQuiz = $pdo->prepare('DELETE FROM quizzes WHERE id = :quiz_id');
        $deleteQuiz->execute(['quiz_id' => $quizId]);
    }
    if ($mediaId > 0) {
        $deleteMedia = $pdo->prepare('DELETE FROM material_media WHERE id = :media_id');
        $deleteMedia->execute(['media_id' => $mediaId]);
    }
    if (is_string($mediaAbsolutePath) && is_file($mediaAbsolutePath)) {
        @unlink($mediaAbsolutePath);
        $mediaDirectory = dirname($mediaAbsolutePath);
        if (is_dir($mediaDirectory)) {
            @rmdir($mediaDirectory);
        }
    }
    if ($materialId > 0) {
        $deleteMaterial = $pdo->prepare('DELETE FROM materials WHERE id = :material_id');
        $deleteMaterial->execute(['material_id' => $materialId]);
    }
    if ($categoryId > 0) {
        $deleteCategory = $pdo->prepare('DELETE FROM categories WHERE id = :category_id');
        $deleteCategory->execute(['category_id' => $categoryId]);
    }
    if ($learnerId > 0) {
        $deleteRole = $pdo->prepare('DELETE FROM user_roles WHERE user_id = :user_id');
        $deleteRole->execute(['user_id' => $learnerId]);
        $deleteUser = $pdo->prepare('DELETE FROM users WHERE id = :user_id');
        $deleteUser->execute(['user_id' => $learnerId]);
    }
}

if ($failure !== null) {
    throw $failure;
}
