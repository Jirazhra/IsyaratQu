<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use IsyaratQu\Support\MaterialContentSupport as Support;
use PDO;
use Throwable;

/** Mengelola kuis, versi kuis, pertanyaan, dan pilihan jawaban Admin. */
final class QuizManagementService
{
    public function __construct(private readonly PDO $pdo)
    {
    }

    /** Daftar kuis Learner hanya menampilkan versi yang sudah diterbitkan. */
    public function getLearnerQuizzes(mixed $categoryId = null): array
    {
        $category = null;
        if ($categoryId !== null && $categoryId !== '') {
            $category = Support::validPositiveId($categoryId);
            if ($category === null) {
                return Support::failure(422, 'ID kategori tidak valid.');
            }
        }

        $sql = "SELECT
                    q.id AS quiz_id,
                    q.category_id,
                    c.name AS category_name,
                    q.title,
                    q.description,
                    qv.id AS quiz_version_id,
                    qv.version_number,
                    qv.published_at,
                    COUNT(DISTINCT qu.id) AS question_count
                FROM quizzes q
                INNER JOIN categories c ON c.id = q.category_id
                INNER JOIN quiz_versions qv
                    ON qv.quiz_id = q.id AND qv.publication_status = 'published'
                LEFT JOIN questions qu ON qu.quiz_version_id = qv.id";
        $params = [];
        if ($category !== null) {
            $sql .= ' WHERE q.category_id = :category_id';
            $params['category_id'] = $category;
        }
        $sql .= ' GROUP BY q.id, q.category_id, c.name, c.display_order, q.title, q.description,
                           qv.id, qv.version_number, qv.published_at
                  ORDER BY c.display_order ASC, q.id DESC';

        $query = $this->pdo->prepare($sql);
        $query->execute($params);
        $rows = $query->fetchAll(PDO::FETCH_ASSOC);

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Daftar kuis berhasil diambil.',
            'data' => [
                'quizzes' => array_map([$this, 'formatQuizSummary'], $rows),
                'total' => count($rows),
            ],
        ];
    }

    /** Detail kuis untuk Learner tanpa kunci dan pembahasan sebelum submit. */
    public function getLearnerQuizDetail(mixed $quizId): array
    {
        $id = Support::validPositiveId($quizId);
        if ($id === null) {
            return Support::failure(422, 'ID kuis tidak valid.');
        }

        $query = $this->pdo->prepare(
            "SELECT
                q.id AS quiz_id,
                q.category_id,
                c.name AS category_name,
                q.title,
                q.description,
                qv.id AS quiz_version_id,
                qv.version_number,
                qv.published_at,
                (SELECT COUNT(*) FROM questions q_count WHERE q_count.quiz_version_id = qv.id) AS question_count
             FROM quizzes q
             INNER JOIN categories c ON c.id = q.category_id
             INNER JOIN quiz_versions qv
                ON qv.quiz_id = q.id AND qv.publication_status = 'published'
             WHERE q.id = :quiz_id
             ORDER BY qv.version_number DESC
             LIMIT 1"
        );
        $query->execute(['quiz_id' => $id]);
        $quiz = $query->fetch(PDO::FETCH_ASSOC);

        if (!$quiz) {
            return Support::failure(404, 'Kuis tidak ditemukan atau belum diterbitkan.');
        }

        $versionId = (int) $quiz['quiz_version_id'];
        $questions = $this->getVersionQuestions($versionId, false);

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Detail kuis berhasil diambil.',
            'data' => [
                'quiz' => $this->formatQuizSummary($quiz),
                'questions' => $questions,
                'total_questions' => count($questions),
            ],
        ];
    }

    /** Daftar seluruh kuis dan status versi terakhir untuk dashboard Admin. */
    public function getAdminQuizzes(): array
    {
        $query = $this->pdo->query(
            'SELECT
                q.id AS quiz_id,
                q.category_id,
                c.name AS category_name,
                q.title,
                q.description,
                q.created_at,
                q.updated_at,
                latest.id AS latest_version_id,
                latest.version_number AS latest_version_number,
                latest.publication_status AS latest_version_status,
                latest.published_at AS latest_published_at,
                (SELECT active.id FROM quiz_versions active
                 WHERE active.quiz_id = q.id AND active.publication_status = \'published\'
                 ORDER BY active.version_number DESC LIMIT 1) AS published_version_id,
                COALESCE(question_counts.question_count, 0) AS question_count
             FROM quizzes q
             INNER JOIN categories c ON c.id = q.category_id
             LEFT JOIN quiz_versions latest
                ON latest.id = (
                    SELECT qv2.id
                    FROM quiz_versions qv2
                    WHERE qv2.quiz_id = q.id
                    ORDER BY qv2.version_number DESC
                    LIMIT 1
                )
             LEFT JOIN (
                SELECT quiz_version_id, COUNT(*) AS question_count
                FROM questions
                GROUP BY quiz_version_id
             ) question_counts ON question_counts.quiz_version_id = latest.id
             ORDER BY q.updated_at DESC, q.id DESC'
        );
        $rows = $query->fetchAll(PDO::FETCH_ASSOC);

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Daftar kuis Admin berhasil diambil.',
            'data' => [
                'quizzes' => array_map([$this, 'formatAdminQuizSummary'], $rows),
                'total' => count($rows),
            ],
        ];
    }

    /** Detail Admin mencakup semua versi, pertanyaan, pilihan, dan kunci. */
    public function getAdminQuizDetail(mixed $quizId): array
    {
        $id = Support::validPositiveId($quizId);
        if ($id === null) {
            return Support::failure(422, 'ID kuis tidak valid.');
        }

        $query = $this->pdo->prepare(
            'SELECT q.id AS quiz_id, q.category_id, c.name AS category_name,
                    q.title, q.description, q.created_at, q.updated_at
             FROM quizzes q
             INNER JOIN categories c ON c.id = q.category_id
             WHERE q.id = :quiz_id
             LIMIT 1'
        );
        $query->execute(['quiz_id' => $id]);
        $quiz = $query->fetch(PDO::FETCH_ASSOC);
        if (!$quiz) {
            return Support::failure(404, 'Kuis tidak ditemukan.');
        }

        $versionQuery = $this->pdo->prepare(
            'SELECT id, quiz_id, version_number, publication_status, created_at, published_at
             FROM quiz_versions
             WHERE quiz_id = :quiz_id
             ORDER BY version_number DESC'
        );
        $versionQuery->execute(['quiz_id' => $id]);
        $versions = [];

        foreach ($versionQuery->fetchAll(PDO::FETCH_ASSOC) as $version) {
            $versionId = (int) $version['id'];
            $questions = $this->getVersionQuestions($versionId, true);
            $versions[] = [
                'id' => $versionId,
                'quiz_id' => (int) $version['quiz_id'],
                'version_number' => (int) $version['version_number'],
                'publication_status' => $version['publication_status'],
                'created_at' => $version['created_at'],
                'published_at' => $version['published_at'],
                'questions' => $questions,
                'total_questions' => count($questions),
            ];
        }

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Detail kuis Admin berhasil diambil.',
            'data' => [
                'quiz' => $this->formatAdminQuizSummary($quiz),
                'versions' => $versions,
            ],
        ];
    }

    /** Membuat kuis beserta versi draft pertama. */
    public function createQuiz(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }

        $validation = $this->validateQuizInput($input);
        if (isset($validation['error'])) {
            return $validation['error'];
        }
        $data = $validation['data'];

        try {
            $this->pdo->beginTransaction();
            $insertQuiz = $this->pdo->prepare(
                'INSERT INTO quizzes (category_id, created_by, title, description)
                 VALUES (:category_id, :created_by, :title, :description)'
            );
            $insertQuiz->execute([
                'category_id' => $data['category_id'],
                'created_by' => $adminId,
                'title' => $data['title'],
                'description' => $data['description'],
            ]);
            $quizId = (int) $this->pdo->lastInsertId();

            $insertVersion = $this->pdo->prepare(
                "INSERT INTO quiz_versions (quiz_id, version_number, publication_status)
                 VALUES (:quiz_id, 1, 'draft')"
            );
            $insertVersion->execute(['quiz_id' => $quizId]);
            $versionId = (int) $this->pdo->lastInsertId();

            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'quiz_created',
                'quiz',
                $quizId,
                'Membuat kuis: ' . $data['title']
            );
            $this->pdo->commit();

            return [
                '_http_status' => 201,
                'success' => true,
                'message' => 'Kuis dan versi draft pertama berhasil dibuat.',
                'data' => [
                    'quiz_id' => $quizId,
                    'quiz_version_id' => $versionId,
                    'version_number' => 1,
                    'publication_status' => 'draft',
                ],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Memperbarui metadata kuis tanpa mengubah versi dan riwayat jawaban. */
    public function updateQuiz(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }
        $quizId = Support::validPositiveId($input['quiz_id'] ?? null);
        if ($quizId === null) {
            return Support::failure(422, 'ID kuis tidak valid.');
        }
        $validation = $this->validateQuizInput($input);
        if (isset($validation['error'])) {
            return $validation['error'];
        }
        $data = $validation['data'];

        try {
            $this->pdo->beginTransaction();
            $lock = $this->pdo->prepare('SELECT id FROM quizzes WHERE id = :quiz_id FOR UPDATE');
            $lock->execute(['quiz_id' => $quizId]);
            if ($lock->fetchColumn() === false) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Kuis tidak ditemukan.');
            }

            $update = $this->pdo->prepare(
                'UPDATE quizzes
                 SET category_id = :category_id,
                     title = :title,
                     description = :description
                 WHERE id = :quiz_id'
            );
            $update->execute([
                'category_id' => $data['category_id'],
                'title' => $data['title'],
                'description' => $data['description'],
                'quiz_id' => $quizId,
            ]);

            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'quiz_updated',
                'quiz',
                $quizId,
                'Memperbarui metadata kuis: ' . $data['title']
            );
            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => 'Informasi kuis berhasil diperbarui.',
                'data' => ['quiz_id' => $quizId],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Membuat versi draft; konten versi sumber dapat disalin bila diminta. */
    public function createVersion(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }
        $quizId = Support::validPositiveId($input['quiz_id'] ?? null);
        $sourceVersionId = null;
        if (array_key_exists('copy_from_version_id', $input) && $input['copy_from_version_id'] !== null) {
            $sourceVersionId = Support::validPositiveId($input['copy_from_version_id']);
            if ($sourceVersionId === null) {
                return Support::failure(422, 'ID versi sumber tidak valid.');
            }
        }
        if ($quizId === null) {
            return Support::failure(422, 'ID kuis tidak valid.');
        }

        try {
            $this->pdo->beginTransaction();
            $quizLock = $this->pdo->prepare('SELECT id FROM quizzes WHERE id = :quiz_id FOR UPDATE');
            $quizLock->execute(['quiz_id' => $quizId]);
            if ($quizLock->fetchColumn() === false) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Kuis tidak ditemukan.');
            }

            $source = null;
            if ($sourceVersionId !== null) {
                $sourceQuery = $this->pdo->prepare(
                    'SELECT id FROM quiz_versions WHERE id = :version_id AND quiz_id = :quiz_id LIMIT 1'
                );
                $sourceQuery->execute([
                    'version_id' => $sourceVersionId,
                    'quiz_id' => $quizId,
                ]);
                $source = $sourceQuery->fetchColumn();
                if ($source === false) {
                    $this->pdo->rollBack();
                    return Support::failure(404, 'Versi sumber tidak ditemukan pada kuis tersebut.');
                }
            }

            $nextVersionQuery = $this->pdo->prepare(
                'SELECT COALESCE(MAX(version_number), 0) + 1
                 FROM quiz_versions WHERE quiz_id = :quiz_id'
            );
            $nextVersionQuery->execute(['quiz_id' => $quizId]);
            $nextVersion = (int) $nextVersionQuery->fetchColumn();

            $insert = $this->pdo->prepare(
                "INSERT INTO quiz_versions (quiz_id, version_number, publication_status)
                 VALUES (:quiz_id, :version_number, 'draft')"
            );
            $insert->execute([
                'quiz_id' => $quizId,
                'version_number' => $nextVersion,
            ]);
            $newVersionId = (int) $this->pdo->lastInsertId();

            $copiedQuestions = 0;
            if ($sourceVersionId !== null) {
                $copiedQuestions = $this->copyVersionQuestions($sourceVersionId, $newVersionId);
            }

            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'quiz_version_created',
                'quiz_version',
                $newVersionId,
                'Membuat versi ' . $nextVersion . ' untuk kuis ID ' . $quizId
            );
            $this->pdo->commit();

            return [
                '_http_status' => 201,
                'success' => true,
                'message' => 'Versi draft kuis berhasil dibuat.',
                'data' => [
                    'quiz_id' => $quizId,
                    'quiz_version_id' => $newVersionId,
                    'version_number' => $nextVersion,
                    'publication_status' => 'draft',
                    'copied_questions' => $copiedQuestions,
                ],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Menambahkan pertanyaan dan seluruh pilihan dalam satu transaksi. */
    public function createQuestion(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }
        $validation = $this->validateQuestionInput($input);
        if (isset($validation['error'])) {
            return $validation['error'];
        }
        $data = $validation['data'];

        try {
            $this->pdo->beginTransaction();
            if (!$this->lockDraftVersion($data['quiz_version_id'])) {
                $this->pdo->rollBack();
                return Support::failure(409, 'Pertanyaan hanya dapat ditambahkan pada versi draft.');
            }

            $orderCheck = $this->pdo->prepare(
                'SELECT id FROM questions
                 WHERE quiz_version_id = :version_id AND display_order = :display_order
                 LIMIT 1 FOR UPDATE'
            );
            $orderCheck->execute([
                'version_id' => $data['quiz_version_id'],
                'display_order' => $data['display_order'],
            ]);
            if ($orderCheck->fetchColumn() !== false) {
                $this->pdo->rollBack();
                return Support::failure(409, 'Urutan pertanyaan sudah digunakan pada versi ini.');
            }

            $insertQuestion = $this->pdo->prepare(
                'INSERT INTO questions
                    (quiz_version_id, material_id, media_id, question_text, explanation, display_order)
                 VALUES
                    (:quiz_version_id, :material_id, :media_id, :question_text, :explanation, :display_order)'
            );
            $insertQuestion->execute([
                'quiz_version_id' => $data['quiz_version_id'],
                'material_id' => $data['material_id'],
                'media_id' => $data['media_id'],
                'question_text' => $data['question_text'],
                'explanation' => $data['explanation'],
                'display_order' => $data['display_order'],
            ]);
            $questionId = (int) $this->pdo->lastInsertId();
            $this->insertOptions($questionId, $data['options']);

            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'quiz_question_created',
                'question',
                $questionId,
                'Menambahkan pertanyaan pada versi kuis ID ' . $data['quiz_version_id']
            );
            $this->pdo->commit();

            return [
                '_http_status' => 201,
                'success' => true,
                'message' => 'Pertanyaan dan pilihan jawaban berhasil dibuat.',
                'data' => [
                    'question_id' => $questionId,
                    'quiz_version_id' => $data['quiz_version_id'],
                    'option_count' => count($data['options']),
                    'correct_option_count' => 1,
                ],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Memperbarui pertanyaan draft; seluruh pilihan dikirim ulang secara lengkap. */
    public function updateQuestion(array $input, int $adminId): array
    {
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }
        $questionId = Support::validPositiveId($input['question_id'] ?? null);
        if ($questionId === null) {
            return Support::failure(422, 'ID pertanyaan tidak valid.');
        }
        $validation = $this->validateQuestionInput($input);
        if (isset($validation['error'])) {
            return $validation['error'];
        }
        $data = $validation['data'];

        try {
            $this->pdo->beginTransaction();
            $questionQuery = $this->pdo->prepare(
                'SELECT q.id, q.quiz_version_id
                 FROM questions q
                 WHERE q.id = :question_id
                 FOR UPDATE'
            );
            $questionQuery->execute(['question_id' => $questionId]);
            $existing = $questionQuery->fetch(PDO::FETCH_ASSOC);
            if (!$existing) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Pertanyaan tidak ditemukan.');
            }
            if ((int) $existing['quiz_version_id'] !== $data['quiz_version_id']) {
                $this->pdo->rollBack();
                return Support::failure(422, 'Versi kuis pertanyaan tidak boleh dipindahkan.');
            }
            if (!$this->lockDraftVersion($data['quiz_version_id'])) {
                $this->pdo->rollBack();
                return Support::failure(409, 'Pertanyaan hanya dapat diubah pada versi draft.');
            }

            $answerCheck = $this->pdo->prepare(
                'SELECT COUNT(*) FROM quiz_attempt_answers WHERE question_id = :question_id'
            );
            $answerCheck->execute(['question_id' => $questionId]);
            if ((int) $answerCheck->fetchColumn() > 0) {
                $this->pdo->rollBack();
                return Support::failure(409, 'Pertanyaan sudah memiliki riwayat jawaban dan tidak dapat diubah. Buat versi kuis baru.');
            }

            $orderCheck = $this->pdo->prepare(
                'SELECT id FROM questions
                 WHERE quiz_version_id = :version_id
                   AND display_order = :display_order
                   AND id <> :question_id
                 LIMIT 1 FOR UPDATE'
            );
            $orderCheck->execute([
                'version_id' => $data['quiz_version_id'],
                'display_order' => $data['display_order'],
                'question_id' => $questionId,
            ]);
            if ($orderCheck->fetchColumn() !== false) {
                $this->pdo->rollBack();
                return Support::failure(409, 'Urutan pertanyaan sudah digunakan pada versi ini.');
            }

            $update = $this->pdo->prepare(
                'UPDATE questions
                 SET material_id = :material_id,
                     media_id = :media_id,
                     question_text = :question_text,
                     explanation = :explanation,
                     display_order = :display_order
                 WHERE id = :question_id'
            );
            $update->execute([
                'material_id' => $data['material_id'],
                'media_id' => $data['media_id'],
                'question_text' => $data['question_text'],
                'explanation' => $data['explanation'],
                'display_order' => $data['display_order'],
                'question_id' => $questionId,
            ]);

            $deleteOptions = $this->pdo->prepare('DELETE FROM question_options WHERE question_id = :question_id');
            $deleteOptions->execute(['question_id' => $questionId]);
            $this->insertOptions($questionId, $data['options']);

            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'quiz_question_updated',
                'question',
                $questionId,
                'Memperbarui pertanyaan pada versi kuis ID ' . $data['quiz_version_id']
            );
            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => 'Pertanyaan dan pilihan jawaban berhasil diperbarui.',
                'data' => ['question_id' => $questionId],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Menghapus pertanyaan draft yang belum memiliki riwayat percobaan. */
    public function deleteQuestion(mixed $questionId, int $adminId): array
    {
        $id = Support::validPositiveId($questionId);
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }
        if ($id === null) {
            return Support::failure(422, 'ID pertanyaan tidak valid.');
        }

        try {
            $this->pdo->beginTransaction();
            $query = $this->pdo->prepare(
                'SELECT id, quiz_version_id FROM questions WHERE id = :question_id FOR UPDATE'
            );
            $query->execute(['question_id' => $id]);
            $question = $query->fetch(PDO::FETCH_ASSOC);
            if (!$question) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Pertanyaan tidak ditemukan.');
            }
            if (!$this->lockDraftVersion((int) $question['quiz_version_id'])) {
                $this->pdo->rollBack();
                return Support::failure(409, 'Pertanyaan hanya dapat dihapus dari versi draft.');
            }

            $answerCheck = $this->pdo->prepare(
                'SELECT COUNT(*) FROM quiz_attempt_answers WHERE question_id = :question_id'
            );
            $answerCheck->execute(['question_id' => $id]);
            if ((int) $answerCheck->fetchColumn() > 0) {
                $this->pdo->rollBack();
                return Support::failure(409, 'Pertanyaan memiliki riwayat jawaban dan tidak dapat dihapus.');
            }

            $deleteOptions = $this->pdo->prepare('DELETE FROM question_options WHERE question_id = :question_id');
            $deleteOptions->execute(['question_id' => $id]);
            $deleteQuestion = $this->pdo->prepare('DELETE FROM questions WHERE id = :question_id');
            $deleteQuestion->execute(['question_id' => $id]);

            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'quiz_question_deleted',
                'question',
                $id,
                'Menghapus pertanyaan draft ID ' . $id
            );
            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => 'Pertanyaan berhasil dihapus dari versi draft.',
                'data' => ['question_id' => $id],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Publishes a quiz version atomically after validating its questions. */
    public function finalizeVersion(mixed $versionId, int $adminId): array
    {
        $id = Support::validPositiveId($versionId);
        if ($adminId <= 0) {
            return Support::failure(401, 'Identitas Admin tidak valid.');
        }
        if ($id === null) {
            return Support::failure(422, 'ID versi kuis tidak valid.');
        }

        try {
            $this->pdo->beginTransaction();
            $versionQuery = $this->pdo->prepare(
                'SELECT id, quiz_id, version_number, publication_status
                 FROM quiz_versions WHERE id = :version_id FOR UPDATE'
            );
            $versionQuery->execute(['version_id' => $id]);
            $version = $versionQuery->fetch(PDO::FETCH_ASSOC);
            if (!$version) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Versi kuis tidak ditemukan.');
            }
            if ($version['publication_status'] !== 'draft') {
                $this->pdo->rollBack();
                return Support::failure(409, 'Hanya versi kerja yang belum tersedia dapat disimpan.');
            }

            // Serialisasi publikasi pada level kuis agar dua versi tidak aktif bersamaan.
            $quizLock = $this->pdo->prepare(
                'SELECT id FROM quizzes WHERE id = :quiz_id FOR UPDATE'
            );
            $quizLock->execute(['quiz_id' => (int) $version['quiz_id']]);
            if ($quizLock->fetchColumn() === false) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Kuis tidak ditemukan.');
            }

            $questionsQuery = $this->pdo->prepare(
                'SELECT id, question_text, media_id
                 FROM questions
                 WHERE quiz_version_id = :version_id
                 ORDER BY display_order ASC, id ASC'
            );
            $questionsQuery->execute(['version_id' => $id]);
            $questions = $questionsQuery->fetchAll(PDO::FETCH_ASSOC);
            if ($questions === []) {
                $this->pdo->rollBack();
                return Support::failure(422, 'Kuis harus memiliki minimal satu pertanyaan lengkap.');
            }

            $errors = [];
            $optionQuery = $this->pdo->prepare(
                "SELECT COUNT(*) AS option_count,
                        SUM(CASE WHEN is_correct = 1 THEN 1 ELSE 0 END) AS correct_count,
                        SUM(CASE WHEN (option_text IS NULL OR TRIM(option_text) = '') AND media_id IS NULL THEN 1 ELSE 0 END) AS empty_count
                 FROM question_options WHERE question_id = :question_id"
            );
            $optionMediaQuery = $this->pdo->prepare(
                'SELECT media_id FROM question_options
                 WHERE question_id = :question_id AND media_id IS NOT NULL'
            );
            foreach ($questions as $question) {
                $questionId = (int) $question['id'];
                if (trim((string) $question['question_text']) === '') {
                    $errors['question_' . $questionId] = 'Teks pertanyaan tidak boleh kosong.';
                    continue;
                }
                if ($question['media_id'] !== null && !$this->isImageMedia((int) $question['media_id'])) {
                    $errors['question_' . $questionId] = 'Gambar pertanyaan harus dapat diakses sebagai media gambar.';
                }
                $optionQuery->execute(['question_id' => $questionId]);
                $counts = $optionQuery->fetch(PDO::FETCH_ASSOC) ?: [];
                $optionCount = (int) ($counts['option_count'] ?? 0);
                $correctCount = (int) ($counts['correct_count'] ?? 0);
                $emptyCount = (int) ($counts['empty_count'] ?? 0);
                if ($optionCount < 2) {
                    $errors['question_' . $questionId] = 'Setiap pertanyaan harus memiliki minimal 2 pilihan.';
                } elseif ($correctCount !== 1) {
                    $errors['question_' . $questionId] = 'Setiap pertanyaan harus memiliki tepat satu jawaban benar.';
                } elseif ($emptyCount > 0) {
                    $errors['question_' . $questionId] = 'Setiap pilihan harus memiliki teks atau gambar.';
                }
                $optionMediaQuery->execute(['question_id' => $questionId]);
                foreach ($optionMediaQuery->fetchAll(PDO::FETCH_COLUMN) as $optionMediaId) {
                    if (!$this->isImageMedia((int) $optionMediaId)) {
                        $errors['question_' . $questionId] = 'Gambar pilihan harus dapat diakses sebagai media gambar.';
                        break;
                    }
                }
            }

            if ($errors !== []) {
                $this->pdo->rollBack();
                return Support::failure(422, 'Kuis belum lengkap dan belum dapat disimpan.', $errors);
            }

            $quizId = (int) $version['quiz_id'];
            $retire = $this->pdo->prepare(
                "UPDATE quiz_versions
                 SET publication_status = 'retired'
                 WHERE quiz_id = :quiz_id AND publication_status = 'published'"
            );
            $retire->execute(['quiz_id' => $quizId]);

            $publish = $this->pdo->prepare(
                "UPDATE quiz_versions
                 SET publication_status = 'published', published_at = CURRENT_TIMESTAMP
                 WHERE id = :version_id"
            );
            $publish->execute(['version_id' => $id]);

            Support::logAdminActivity(
                $this->pdo,
                $adminId,
                'quiz_version_auto_published',
                'quiz_version',
                $id,
                'Menyimpan dan menyediakan versi ' . (int) $version['version_number'] . ' untuk kuis ID ' . $quizId
            );
            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => 'Kuis berhasil disimpan dan tersedia bagi pelajar.',
                'data' => [
                    'quiz_id' => $quizId,
                    'quiz_version_id' => $id,
                    'version_number' => (int) $version['version_number'],
                    'publication_status' => 'published',
                ],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Mengambil pertanyaan dan opsi; kunci hanya disertakan untuk Admin. */
    public function getVersionQuestions(int $versionId, bool $includeCorrect): array
    {
        $query = $this->pdo->prepare(
            'SELECT
                q.id, q.material_id, q.media_id, q.question_text,
                q.explanation, q.display_order,
                qm.caption AS question_media_caption,
                qm.alt_text AS question_media_alt_text
             FROM questions q
             LEFT JOIN material_media qm ON qm.id = q.media_id
             WHERE q.quiz_version_id = :version_id
             ORDER BY q.display_order ASC, q.id ASC'
        );
        $query->execute(['version_id' => $versionId]);
        $questions = [];

        $optionQuery = $this->pdo->prepare(
            'SELECT
                qo.id, qo.question_id, qo.option_text, qo.media_id,
                qo.is_correct, qo.display_order,
                om.caption AS option_media_caption,
                om.alt_text AS option_media_alt_text
             FROM question_options qo
             LEFT JOIN material_media om ON om.id = qo.media_id
             WHERE qo.question_id = :question_id
             ORDER BY qo.display_order ASC, qo.id ASC'
        );

        foreach ($query->fetchAll(PDO::FETCH_ASSOC) as $row) {
            $questionId = (int) $row['id'];
            $optionQuery->execute(['question_id' => $questionId]);
            $options = [];

            foreach ($optionQuery->fetchAll(PDO::FETCH_ASSOC) as $option) {
                $formattedOption = [
                    'id' => (int) $option['id'],
                    'question_id' => (int) $option['question_id'],
                    'option_text' => $option['option_text'],
                    'media' => $this->formatMedia(
                        $option['media_id'],
                        $option['option_media_caption'],
                        $option['option_media_alt_text']
                    ),
                    'display_order' => (int) $option['display_order'],
                ];
                if ($includeCorrect) {
                    $formattedOption['is_correct'] = (bool) $option['is_correct'];
                }
                $options[] = $formattedOption;
            }

            $formattedQuestion = [
                'id' => $questionId,
                'material_id' => $row['material_id'] === null ? null : (int) $row['material_id'],
                'question_text' => $row['question_text'],
                'media' => $this->formatMedia(
                    $row['media_id'],
                    $row['question_media_caption'],
                    $row['question_media_alt_text']
                ),
                'display_order' => (int) $row['display_order'],
                'options' => $options,
            ];
            if ($includeCorrect) {
                $formattedQuestion['explanation'] = $row['explanation'];
            }
            $questions[] = $formattedQuestion;
        }

        return $questions;
    }

    private function validateQuizInput(array $input): array
    {
        $categoryId = Support::validPositiveId($input['category_id'] ?? null);
        $title = $input['title'] ?? null;
        $description = $input['description'] ?? null;

        if ($categoryId === null) {
            return ['error' => Support::failure(422, 'ID kategori wajib diisi.')];
        }
        if (!Support::categoryExists($this->pdo, $categoryId)) {
            return ['error' => Support::failure(422, 'Kategori tidak ditemukan.')];
        }
        if (!is_string($title) || trim($title) === '' || Support::textLength(trim($title)) > 150) {
            return ['error' => Support::failure(422, 'Judul kuis wajib diisi dan maksimal 150 karakter.')];
        }
        if ($description !== null && !is_string($description)) {
            return ['error' => Support::failure(422, 'Deskripsi kuis harus berupa teks.')];
        }
        if (is_string($description) && Support::textLength($description) > 10000) {
            return ['error' => Support::failure(422, 'Deskripsi kuis maksimal 10.000 karakter.')];
        }

        return ['data' => [
            'category_id' => $categoryId,
            'title' => trim($title),
            'description' => is_string($description) && trim($description) !== '' ? trim($description) : null,
        ]];
    }

    private function validateQuestionInput(array $input): array
    {
        $versionId = Support::validPositiveId($input['quiz_version_id'] ?? null);
        $questionText = $input['question_text'] ?? null;
        $explanation = $input['explanation'] ?? null;
        $materialId = null;
        $mediaId = null;

        if ($versionId === null) {
            return ['error' => Support::failure(422, 'ID versi kuis wajib diisi.')];
        }
        if (!is_string($questionText) || trim($questionText) === '' || Support::textLength(trim($questionText)) > 10000) {
            return ['error' => Support::failure(422, 'Pertanyaan wajib diisi dan maksimal 10.000 karakter.')];
        }
        if ($explanation !== null && !is_string($explanation)) {
            return ['error' => Support::failure(422, 'Pembahasan harus berupa teks.')];
        }
        if (is_string($explanation) && Support::textLength($explanation) > 10000) {
            return ['error' => Support::failure(422, 'Pembahasan maksimal 10.000 karakter.')];
        }

        if (array_key_exists('material_id', $input) && $input['material_id'] !== null && $input['material_id'] !== '') {
            $materialId = Support::validPositiveId($input['material_id']);
            if ($materialId === null || !Support::materialExists($this->pdo, $materialId)) {
                return ['error' => Support::failure(422, 'Materi terkait tidak ditemukan.')];
            }
        }
        if (array_key_exists('media_id', $input) && $input['media_id'] !== null && $input['media_id'] !== '') {
            $mediaId = Support::validPositiveId($input['media_id']);
            if ($mediaId === null || !$this->isImageMedia($mediaId)) {
                return ['error' => Support::failure(422, 'Media pertanyaan harus berupa gambar yang tersedia.')];
            }
        }

        $displayOrder = array_key_exists('display_order', $input)
            ? Support::validUnsignedInt($input['display_order'])
            : null;
        if ($displayOrder === null) {
            return ['error' => Support::failure(422, 'Urutan pertanyaan tidak valid.')];
        }

        $rawOptions = $input['options'] ?? null;
        if (!is_array($rawOptions) || !array_is_list($rawOptions) || count($rawOptions) < 2) {
            return ['error' => Support::failure(422, 'Setiap pertanyaan harus memiliki minimal 2 pilihan jawaban.')];
        }

        $options = [];
        $optionOrders = [];
        $correctCount = 0;
        foreach ($rawOptions as $index => $option) {
            if (!is_array($option)) {
                return ['error' => Support::failure(422, 'Format pilihan jawaban tidak valid.')];
            }

            $optionText = $option['option_text'] ?? null;
            if ($optionText !== null && !is_string($optionText)) {
                return ['error' => Support::failure(422, 'Teks pilihan jawaban harus berupa teks.')];
            }
            $optionText = is_string($optionText) && trim($optionText) !== '' ? trim($optionText) : null;
            if ($optionText !== null && Support::textLength($optionText) > 2000) {
                return ['error' => Support::failure(422, 'Teks pilihan jawaban maksimal 2.000 karakter.')];
            }

            $optionMediaId = null;
            if (array_key_exists('media_id', $option) && $option['media_id'] !== null && $option['media_id'] !== '') {
                $optionMediaId = Support::validPositiveId($option['media_id']);
                if ($optionMediaId === null || !$this->isImageMedia($optionMediaId)) {
                    return ['error' => Support::failure(422, 'Media pilihan jawaban harus berupa gambar yang tersedia.')];
                }
            }
            if ($optionText === null && $optionMediaId === null) {
                return ['error' => Support::failure(422, 'Setiap pilihan harus memiliki teks atau gambar.')];
            }

            $isCorrect = $this->parseBoolean($option['is_correct'] ?? null);
            if ($isCorrect === null) {
                return ['error' => Support::failure(422, 'Status jawaban benar harus berupa boolean.')];
            }
            if ($isCorrect) {
                $correctCount++;
            }

            $optionOrder = array_key_exists('display_order', $option)
                ? Support::validUnsignedInt($option['display_order'])
                : $index + 1;
            if ($optionOrder === null) {
                return ['error' => Support::failure(422, 'Urutan pilihan jawaban tidak valid.')];
            }
            if (in_array($optionOrder, $optionOrders, true)) {
                return ['error' => Support::failure(422, 'Urutan pilihan jawaban tidak boleh sama.')];
            }
            $optionOrders[] = $optionOrder;

            $options[] = [
                'option_text' => $optionText,
                'media_id' => $optionMediaId,
                'is_correct' => $isCorrect,
                'display_order' => $optionOrder,
            ];
        }

        if ($correctCount !== 1) {
            return ['error' => Support::failure(422, 'Setiap pertanyaan wajib memiliki tepat satu jawaban benar.')];
        }

        return ['data' => [
            'quiz_version_id' => $versionId,
            'material_id' => $materialId,
            'media_id' => $mediaId,
            'question_text' => trim($questionText),
            'explanation' => is_string($explanation) && trim($explanation) !== '' ? trim($explanation) : null,
            'display_order' => $displayOrder,
            'options' => $options,
        ]];
    }

    private function lockDraftVersion(int $versionId): bool
    {
        $query = $this->pdo->prepare(
            'SELECT id FROM quiz_versions
             WHERE id = :version_id AND publication_status = \'draft\'
             FOR UPDATE'
        );
        $query->execute(['version_id' => $versionId]);
        return $query->fetchColumn() !== false;
    }

    private function insertOptions(int $questionId, array $options): void
    {
        $insert = $this->pdo->prepare(
            'INSERT INTO question_options
                (question_id, option_text, media_id, is_correct, display_order)
             VALUES
                (:question_id, :option_text, :media_id, :is_correct, :display_order)'
        );
        foreach ($options as $option) {
            $insert->execute([
                'question_id' => $questionId,
                'option_text' => $option['option_text'],
                'media_id' => $option['media_id'],
                'is_correct' => $option['is_correct'] ? 1 : 0,
                'display_order' => $option['display_order'],
            ]);
        }
    }

    private function copyVersionQuestions(int $sourceVersionId, int $targetVersionId): int
    {
        $questionQuery = $this->pdo->prepare(
            'SELECT id, material_id, media_id, question_text, explanation, display_order
             FROM questions
             WHERE quiz_version_id = :version_id
             ORDER BY display_order ASC, id ASC'
        );
        $questionQuery->execute(['version_id' => $sourceVersionId]);
        $questions = $questionQuery->fetchAll(PDO::FETCH_ASSOC);

        $insertQuestion = $this->pdo->prepare(
            'INSERT INTO questions
                (quiz_version_id, material_id, media_id, question_text, explanation, display_order)
             VALUES
                (:version_id, :material_id, :media_id, :question_text, :explanation, :display_order)'
        );
        $optionQuery = $this->pdo->prepare(
            'SELECT option_text, media_id, is_correct, display_order
             FROM question_options
             WHERE question_id = :question_id
             ORDER BY display_order ASC, id ASC'
        );
        $insertOption = $this->pdo->prepare(
            'INSERT INTO question_options
                (question_id, option_text, media_id, is_correct, display_order)
             VALUES
                (:question_id, :option_text, :media_id, :is_correct, :display_order)'
        );

        foreach ($questions as $question) {
            $insertQuestion->execute([
                'version_id' => $targetVersionId,
                'material_id' => $question['material_id'],
                'media_id' => $question['media_id'],
                'question_text' => $question['question_text'],
                'explanation' => $question['explanation'],
                'display_order' => $question['display_order'],
            ]);
            $newQuestionId = (int) $this->pdo->lastInsertId();
            $optionQuery->execute(['question_id' => $question['id']]);
            foreach ($optionQuery->fetchAll(PDO::FETCH_ASSOC) as $option) {
                $insertOption->execute([
                    'question_id' => $newQuestionId,
                    'option_text' => $option['option_text'],
                    'media_id' => $option['media_id'],
                    'is_correct' => $option['is_correct'],
                    'display_order' => $option['display_order'],
                ]);
            }
        }

        return count($questions);
    }

    private function isImageMedia(int $mediaId): bool
    {
        $query = $this->pdo->prepare(
            "SELECT mm.id
             FROM material_media mm
             INNER JOIN materials m ON m.id = mm.material_id
             WHERE mm.id = :media_id
               AND mm.media_type = 'image'
               AND m.publication_status = 'published'
             LIMIT 1"
        );
        $query->execute(['media_id' => $mediaId]);
        return $query->fetchColumn() !== false;
    }

    private function parseBoolean(mixed $value): ?bool
    {
        if (is_bool($value)) {
            return $value;
        }
        if ($value === 1 || $value === '1') {
            return true;
        }
        if ($value === 0 || $value === '0') {
            return false;
        }
        return null;
    }

    private function formatMedia(mixed $mediaId, mixed $caption, mixed $altText): ?array
    {
        if ($mediaId === null) {
            return null;
        }
        $id = (int) $mediaId;
        return [
            'id' => $id,
            'file_path' => '/api/material-media/file?id=' . $id,
            'caption' => $caption,
            'alt_text' => $altText,
        ];
    }

    private function formatQuizSummary(array $row): array
    {
        return [
            'quiz_id' => (int) $row['quiz_id'],
            'category_id' => (int) $row['category_id'],
            'category_name' => $row['category_name'] ?? null,
            'title' => $row['title'],
            'description' => $row['description'],
            'quiz_version_id' => (int) $row['quiz_version_id'],
            'version_number' => (int) $row['version_number'],
            'published_at' => $row['published_at'],
            'question_count' => (int) ($row['question_count'] ?? 0),
        ];
    }

    private function formatAdminQuizSummary(array $row): array
    {
        return [
            'quiz_id' => (int) $row['quiz_id'],
            'category_id' => (int) $row['category_id'],
            'category_name' => $row['category_name'] ?? null,
            'title' => $row['title'],
            'description' => $row['description'],
            'latest_version' => ($row['latest_version_id'] ?? null) === null
                ? null
                : [
                    'id' => (int) $row['latest_version_id'],
                    'version_number' => (int) $row['latest_version_number'],
                    'publication_status' => $row['latest_version_status'],
                    'published_at' => $row['latest_published_at'] ?? null,
                    'question_count' => (int) ($row['question_count'] ?? 0),
                ],
            'availability' => ($row['published_version_id'] ?? null) === null
                ? 'unavailable'
                : 'available',
            'created_at' => $row['created_at'] ?? null,
            'updated_at' => $row['updated_at'] ?? null,
        ];
    }
}
