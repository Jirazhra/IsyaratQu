<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use IsyaratQu\Support\MaterialContentSupport as Support;
use PDO;
use Throwable;

/** Mengelola percobaan kuis Learner dan menghitung nilai di backend. */
final class QuizAttemptService
{
    public function __construct(private readonly PDO $pdo)
    {
    }

    /** Memulai percobaan baru dari versi kuis yang sedang published. */
    public function startAttempt(int $userId, mixed $quizId): array
    {
        $id = Support::validPositiveId($quizId);
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }
        if ($id === null) {
            return Support::failure(422, 'ID kuis tidak valid.');
        }

        try {
            $this->pdo->beginTransaction();
            $versionQuery = $this->pdo->prepare(
                "SELECT qv.id, qv.version_number, q.title, q.description
                 FROM quiz_versions qv
                 INNER JOIN quizzes q ON q.id = qv.quiz_id
                 WHERE qv.quiz_id = :quiz_id
                   AND qv.publication_status = 'published'
                 ORDER BY qv.version_number DESC
                 LIMIT 1
                 FOR UPDATE"
            );
            $versionQuery->execute(['quiz_id' => $id]);
            $version = $versionQuery->fetch(PDO::FETCH_ASSOC);
            if (!$version) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Kuis tidak ditemukan atau belum diterbitkan.');
            }

            $versionId = (int) $version['id'];
            $questionCountQuery = $this->pdo->prepare(
                'SELECT COUNT(*) FROM questions WHERE quiz_version_id = :version_id'
            );
            $questionCountQuery->execute(['version_id' => $versionId]);
            $questionCount = (int) $questionCountQuery->fetchColumn();
            if ($questionCount < 1) {
                $this->pdo->rollBack();
                return Support::failure(409, 'Kuis belum memiliki pertanyaan yang dapat dikerjakan.');
            }

            // Lock versi kuis membuat nomor percobaan untuk versi yang sama
            // dihitung secara berurutan ketika beberapa request datang bersamaan.
            $attemptNumberQuery = $this->pdo->prepare(
                'SELECT COALESCE(MAX(attempt_number), 0) + 1
                 FROM quiz_attempts
                 WHERE user_id = :user_id AND quiz_version_id = :version_id'
            );
            $attemptNumberQuery->execute([
                'user_id' => $userId,
                'version_id' => $versionId,
            ]);
            $attemptNumber = (int) $attemptNumberQuery->fetchColumn();

            $insert = $this->pdo->prepare(
                "INSERT INTO quiz_attempts
                    (user_id, quiz_version_id, attempt_number, attempt_status, total_questions)
                 VALUES
                    (:user_id, :version_id, :attempt_number, 'in_progress', :total_questions)"
            );
            $insert->execute([
                'user_id' => $userId,
                'version_id' => $versionId,
                'attempt_number' => $attemptNumber,
                'total_questions' => $questionCount,
            ]);
            $attemptId = (int) $this->pdo->lastInsertId();
            $this->pdo->commit();

            $questions = (new QuizManagementService($this->pdo))
                ->getVersionQuestions($versionId, false);

            return [
                '_http_status' => 201,
                'success' => true,
                'message' => 'Percobaan kuis berhasil dimulai.',
                'data' => [
                    'attempt' => [
                        'attempt_id' => $attemptId,
                        'quiz_id' => $id,
                        'quiz_version_id' => $versionId,
                        'quiz_title' => $version['title'],
                        'version_number' => (int) $version['version_number'],
                        'attempt_number' => $attemptNumber,
                        'attempt_status' => 'in_progress',
                        'total_questions' => $questionCount,
                    ],
                    'questions' => $questions,
                ],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Menyimpan satu pilihan; status benar tidak dikirim kembali sebelum submit. */
    public function saveAnswer(int $userId, array $input): array
    {
        $attemptId = Support::validPositiveId($input['attempt_id'] ?? null);
        $questionId = Support::validPositiveId($input['question_id'] ?? null);
        $optionId = Support::validPositiveId($input['selected_option_id'] ?? null);

        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }
        if ($attemptId === null || $questionId === null || $optionId === null) {
            return Support::failure(422, 'ID percobaan, pertanyaan, dan pilihan wajib diisi.');
        }

        try {
            $this->pdo->beginTransaction();
            $attemptQuery = $this->pdo->prepare(
                'SELECT id, quiz_version_id, attempt_status
                 FROM quiz_attempts
                 WHERE id = :attempt_id AND user_id = :user_id
                 FOR UPDATE'
            );
            $attemptQuery->execute([
                'attempt_id' => $attemptId,
                'user_id' => $userId,
            ]);
            $attempt = $attemptQuery->fetch(PDO::FETCH_ASSOC);

            if (!$attempt) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Percobaan kuis tidak ditemukan.');
            }
            if ($attempt['attempt_status'] !== 'in_progress') {
                $this->pdo->rollBack();
                return Support::failure(409, 'Jawaban tidak dapat diubah karena percobaan sudah ditutup.');
            }

            $optionQuery = $this->pdo->prepare(
                'SELECT qo.id, qo.is_correct
                 FROM questions q
                 INNER JOIN question_options qo ON qo.question_id = q.id
                 WHERE q.id = :question_id
                   AND q.quiz_version_id = :version_id
                   AND qo.id = :option_id
                 LIMIT 1'
            );
            $optionQuery->execute([
                'question_id' => $questionId,
                'version_id' => (int) $attempt['quiz_version_id'],
                'option_id' => $optionId,
            ]);
            $option = $optionQuery->fetch(PDO::FETCH_ASSOC);
            if (!$option) {
                $this->pdo->rollBack();
                return Support::failure(422, 'Pilihan jawaban tidak sesuai dengan pertanyaan pada percobaan ini.');
            }

            $save = $this->pdo->prepare(
                'INSERT INTO quiz_attempt_answers
                    (attempt_id, question_id, selected_option_id, is_correct, answered_at)
                 VALUES
                    (:attempt_id, :question_id, :selected_option_id, :is_correct, CURRENT_TIMESTAMP)
                 ON DUPLICATE KEY UPDATE
                    selected_option_id = :selected_option_id_update,
                    is_correct = :is_correct_update,
                    answered_at = CURRENT_TIMESTAMP'
            );
            $isCorrect = (int) $option['is_correct'];
            $save->execute([
                'attempt_id' => $attemptId,
                'question_id' => $questionId,
                'selected_option_id' => $optionId,
                'is_correct' => $isCorrect,
                'selected_option_id_update' => $optionId,
                'is_correct_update' => $isCorrect,
            ]);
            $this->pdo->commit();

            return [
                '_http_status' => 200,
                'success' => true,
                'message' => 'Jawaban berhasil disimpan.',
                'data' => [
                    'attempt_id' => $attemptId,
                    'question_id' => $questionId,
                    'answer_saved' => true,
                ],
            ];
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Menyelesaikan percobaan dan menghitung skor dari kunci di database. */
    public function submitAttempt(int $userId, mixed $attemptId): array
    {
        $id = Support::validPositiveId($attemptId);
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }
        if ($id === null) {
            return Support::failure(422, 'ID percobaan kuis tidak valid.');
        }

        try {
            $this->pdo->beginTransaction();
            $attemptQuery = $this->pdo->prepare(
                'SELECT id, quiz_version_id, attempt_status, total_questions
                 FROM quiz_attempts
                 WHERE id = :attempt_id AND user_id = :user_id
                 FOR UPDATE'
            );
            $attemptQuery->execute([
                'attempt_id' => $id,
                'user_id' => $userId,
            ]);
            $attempt = $attemptQuery->fetch(PDO::FETCH_ASSOC);

            if (!$attempt) {
                $this->pdo->rollBack();
                return Support::failure(404, 'Percobaan kuis tidak ditemukan.');
            }
            if ($attempt['attempt_status'] !== 'in_progress') {
                $this->pdo->rollBack();
                return Support::failure(409, 'Percobaan kuis sudah ditutup.');
            }

            $versionId = (int) $attempt['quiz_version_id'];
            $totalQuestions = (int) $attempt['total_questions'];
            if ($totalQuestions < 1) {
                $this->pdo->rollBack();
                return Support::failure(409, 'Percobaan tidak memiliki pertanyaan.');
            }

            // Soal yang tidak dijawab tetap dihitung sebagai salah.
            $unanswered = $this->pdo->prepare(
                'INSERT INTO quiz_attempt_answers
                    (attempt_id, question_id, selected_option_id, is_correct, answered_at)
                 SELECT
                    :attempt_id, q.id, NULL, 0, NULL
                 FROM questions q
                 LEFT JOIN quiz_attempt_answers qa
                    ON qa.attempt_id = :attempt_id_check
                   AND qa.question_id = q.id
                 WHERE q.quiz_version_id = :version_id
                   AND qa.id IS NULL'
            );
            $unanswered->execute([
                'attempt_id' => $id,
                'attempt_id_check' => $id,
                'version_id' => $versionId,
            ]);

            $correctQuery = $this->pdo->prepare(
                'SELECT COUNT(*)
                 FROM quiz_attempt_answers
                 WHERE attempt_id = :attempt_id AND is_correct = 1'
            );
            $correctQuery->execute(['attempt_id' => $id]);
            $correctAnswers = (int) $correctQuery->fetchColumn();
            $score = round(($correctAnswers / $totalQuestions) * 100, 2);

            $complete = $this->pdo->prepare(
                "UPDATE quiz_attempts
                 SET attempt_status = 'completed',
                     correct_answers = :correct_answers,
                     score = :score,
                     completed_at = CURRENT_TIMESTAMP
                 WHERE id = :attempt_id AND user_id = :user_id"
            );
            $complete->execute([
                'correct_answers' => $correctAnswers,
                'score' => number_format($score, 2, '.', ''),
                'attempt_id' => $id,
                'user_id' => $userId,
            ]);
            $this->pdo->commit();

            return $this->getAttemptDetail($userId, $id);
        } catch (Throwable $exception) {
            Support::rollback($this->pdo);
            throw $exception;
        }
    }

    /** Riwayat percobaan hanya untuk akun Learner yang sedang login. */
    public function getAttemptHistory(int $userId): array
    {
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }

        $query = $this->pdo->prepare(
            'SELECT
                qa.id AS attempt_id,
                q.id AS quiz_id,
                q.title AS quiz_title,
                qv.id AS quiz_version_id,
                qv.version_number,
                qa.attempt_number,
                qa.attempt_status,
                qa.total_questions,
                qa.correct_answers,
                qa.score,
                qa.started_at,
                qa.completed_at
             FROM quiz_attempts qa
             INNER JOIN quiz_versions qv ON qv.id = qa.quiz_version_id
             INNER JOIN quizzes q ON q.id = qv.quiz_id
             WHERE qa.user_id = :user_id
             ORDER BY qa.started_at DESC, qa.id DESC
             LIMIT 100'
        );
        $query->execute(['user_id' => $userId]);
        $rows = $query->fetchAll(PDO::FETCH_ASSOC);

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Riwayat kuis berhasil diambil.',
            'data' => [
                'attempts' => array_map([$this, 'formatAttemptSummary'], $rows),
                'total' => count($rows),
            ],
        ];
    }

    /** Detail percobaan; kunci dan pembahasan hanya tampil setelah submit. */
    public function getAttemptDetail(int $userId, mixed $attemptId): array
    {
        $id = Support::validPositiveId($attemptId);
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }
        if ($id === null) {
            return Support::failure(422, 'ID percobaan kuis tidak valid.');
        }

        $attemptQuery = $this->pdo->prepare(
            'SELECT
                qa.id AS attempt_id,
                qa.user_id,
                qa.quiz_version_id,
                qa.attempt_number,
                qa.attempt_status,
                qa.total_questions,
                qa.correct_answers,
                qa.score,
                qa.started_at,
                qa.completed_at,
                q.id AS quiz_id,
                q.title AS quiz_title,
                qv.version_number
             FROM quiz_attempts qa
             INNER JOIN quiz_versions qv ON qv.id = qa.quiz_version_id
             INNER JOIN quizzes q ON q.id = qv.quiz_id
             WHERE qa.id = :attempt_id AND qa.user_id = :user_id
             LIMIT 1'
        );
        $attemptQuery->execute([
            'attempt_id' => $id,
            'user_id' => $userId,
        ]);
        $attempt = $attemptQuery->fetch(PDO::FETCH_ASSOC);
        if (!$attempt) {
            return Support::failure(404, 'Percobaan kuis tidak ditemukan.');
        }

        $isCompleted = $attempt['attempt_status'] === 'completed';
        $questions = (new QuizManagementService($this->pdo))
            ->getVersionQuestions((int) $attempt['quiz_version_id'], $isCompleted);

        $answerQuery = $this->pdo->prepare(
            'SELECT question_id, selected_option_id, is_correct
             FROM quiz_attempt_answers
             WHERE attempt_id = :attempt_id'
        );
        $answerQuery->execute(['attempt_id' => $id]);
        $answers = [];
        foreach ($answerQuery->fetchAll(PDO::FETCH_ASSOC) as $answer) {
            $answers[(int) $answer['question_id']] = $answer;
        }

        foreach ($questions as &$question) {
            $questionId = (int) $question['id'];
            $answer = $answers[$questionId] ?? null;
            $selectedOptionId = $answer === null || $answer['selected_option_id'] === null
                ? null
                : (int) $answer['selected_option_id'];
            $question['selected_option_id'] = $selectedOptionId;
            $question['is_correct'] = $isCompleted
                ? (bool) ($answer['is_correct'] ?? false)
                : null;

            foreach ($question['options'] as &$option) {
                $option['is_selected'] = $selectedOptionId !== null
                    && (int) $option['id'] === $selectedOptionId;
            }
            unset($option);
        }
        unset($question);

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Detail percobaan kuis berhasil diambil.',
            'data' => [
                'attempt' => $this->formatAttemptSummary($attempt),
                'questions' => $questions,
            ],
        ];
    }

    /** Menutup percobaan yang Learner tinggalkan tanpa mengirim hasil. */
    public function abandonAttempt(int $userId, mixed $attemptId): array
    {
        $id = Support::validPositiveId($attemptId);
        if ($userId <= 0) {
            return Support::failure(401, 'Identitas pengguna tidak valid.');
        }
        if ($id === null) {
            return Support::failure(422, 'ID percobaan kuis tidak valid.');
        }

        $query = $this->pdo->prepare(
            "UPDATE quiz_attempts
             SET attempt_status = 'abandoned'
             WHERE id = :attempt_id
               AND user_id = :user_id
               AND attempt_status = 'in_progress'"
        );
        $query->execute([
            'attempt_id' => $id,
            'user_id' => $userId,
        ]);
        if ($query->rowCount() < 1) {
            return Support::failure(404, 'Percobaan aktif tidak ditemukan.');
        }

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Percobaan kuis ditandai sebagai ditinggalkan.',
            'data' => [
                'attempt_id' => $id,
                'attempt_status' => 'abandoned',
            ],
        ];
    }

    private function formatAttemptSummary(array $row): array
    {
        return [
            'attempt_id' => (int) $row['attempt_id'],
            'quiz_id' => (int) $row['quiz_id'],
            'quiz_title' => $row['quiz_title'],
            'quiz_version_id' => (int) $row['quiz_version_id'],
            'version_number' => (int) $row['version_number'],
            'attempt_number' => (int) $row['attempt_number'],
            'attempt_status' => $row['attempt_status'],
            'total_questions' => (int) $row['total_questions'],
            'correct_answers' => (int) $row['correct_answers'],
            'score' => $row['score'] === null ? null : (float) $row['score'],
            'started_at' => $row['started_at'],
            'completed_at' => $row['completed_at'],
        ];
    }
}
