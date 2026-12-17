<?php

declare(strict_types=1);

namespace IsyaratQu\Services;

use PDO;

/**
 * Menyediakan ringkasan agregat untuk halaman Dashboard Admin.
 */
final class AdminDashboardService
{
    public function __construct(private readonly PDO $pdo)
    {
    }

    public function getDashboard(): array
    {
        $summaryQuery = $this->pdo->query(
            "SELECT
                (SELECT COUNT(*) FROM materials) AS total_materials,
                (SELECT COUNT(*) FROM quizzes) AS total_quizzes,
                (
                    SELECT COUNT(DISTINCT ur.user_id)
                    FROM user_roles ur
                    INNER JOIN roles r ON r.id = ur.role_id
                    WHERE r.name = 'learner'
                ) AS total_learners,
                (
                    SELECT COUNT(*)
                    FROM practice_sessions ps
                    WHERE EXISTS (
                        SELECT 1
                        FROM user_roles ur
                        INNER JOIN roles r ON r.id = ur.role_id
                        WHERE ur.user_id = ps.user_id
                          AND r.name = 'learner'
                    )
                ) AS total_practice_sessions"
        );

        $summary = $summaryQuery->fetch(PDO::FETCH_ASSOC) ?: [];

        $materialsQuery = $this->pdo->query(
            'SELECT
                m.id,
                m.title,
                c.name AS category_name,
                m.publication_status,
                m.content_version,
                m.updated_at
             FROM materials m
             INNER JOIN categories c ON c.id = m.category_id
             ORDER BY m.updated_at DESC, m.id DESC
             LIMIT 3'
        );

        $recentMaterials = array_map(
            static fn (array $row): array => [
                'id' => (int) $row['id'],
                'title' => $row['title'],
                'category_name' => $row['category_name'],
                'publication_status' => $row['publication_status'],
                'content_version' => (int) $row['content_version'],
                'updated_at' => $row['updated_at'],
            ],
            $materialsQuery->fetchAll(PDO::FETCH_ASSOC)
        );

        return [
            '_http_status' => 200,
            'success' => true,
            'message' => 'Ringkasan dashboard Admin berhasil diambil.',
            'data' => [
                'summary' => [
                    'total_materials' => (int) ($summary['total_materials'] ?? 0),
                    'total_quizzes' => (int) ($summary['total_quizzes'] ?? 0),
                    'total_learners' => (int) ($summary['total_learners'] ?? 0),
                    'total_practice_sessions' => (int) ($summary['total_practice_sessions'] ?? 0),
                ],
                'recent_materials' => $recentMaterials,
            ],
        ];
    }
}
