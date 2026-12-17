-- ISYARATQU DATABASE SCHEMA v1.0 | MySQL 8.4 | Laragon
-- 17 tabel inti. Jalankan pada koneksi MySQL lokal.
CREATE DATABASE IF NOT EXISTS `isyaratqu` CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE `isyaratqu`;

CREATE TABLE IF NOT EXISTS `roles` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
 `name` VARCHAR(30) NOT NULL,
 `description` VARCHAR(150) NULL,
 `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), UNIQUE KEY `uq_roles_name` (`name`)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `users` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
 `username` VARCHAR(50) NOT NULL,
 `password_hash` VARCHAR(255) NOT NULL,
 `display_name` VARCHAR(100) NOT NULL,
 `avatar_path` VARCHAR(255) NULL,
 `account_status` ENUM('active','inactive') NOT NULL DEFAULT 'active',
 `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), UNIQUE KEY `uq_users_username` (`username`),
 KEY `idx_users_account_status` (`account_status`)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `user_roles` (
 `user_id` BIGINT UNSIGNED NOT NULL, `role_id` BIGINT UNSIGNED NOT NULL,
 `assigned_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (`user_id`,`role_id`), KEY `idx_user_roles_role_id` (`role_id`),
 CONSTRAINT `fk_user_roles_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON UPDATE CASCADE ON DELETE CASCADE,
 CONSTRAINT `fk_user_roles_role` FOREIGN KEY (`role_id`) REFERENCES `roles` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `categories` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `parent_id` BIGINT UNSIGNED NULL,
 `name` VARCHAR(100) NOT NULL, `slug` VARCHAR(120) NOT NULL,
 `description` TEXT NULL, `display_order` INT UNSIGNED NOT NULL DEFAULT 0,
 `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), UNIQUE KEY `uq_categories_slug` (`slug`),
 KEY `idx_categories_parent_order` (`parent_id`,`display_order`),
 CONSTRAINT `fk_categories_parent` FOREIGN KEY (`parent_id`) REFERENCES `categories` (`id`) ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `materials` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `category_id` BIGINT UNSIGNED NOT NULL,
 `created_by` BIGINT UNSIGNED NOT NULL, `title` VARCHAR(150) NOT NULL,
 `arabic_text` VARCHAR(100) NULL, `description` TEXT NULL, `instruction` TEXT NULL,
 `display_order` INT UNSIGNED NOT NULL DEFAULT 0,
 `publication_status` ENUM('draft','published','withdrawn') NOT NULL DEFAULT 'draft',
 `published_at` TIMESTAMP NULL, `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), KEY `idx_materials_category_status_order` (`category_id`,`publication_status`,`display_order`),
 KEY `idx_materials_created_by` (`created_by`),
 CONSTRAINT `fk_materials_category` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT,
 CONSTRAINT `fk_materials_creator` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `material_media` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `material_id` BIGINT UNSIGNED NOT NULL,
 `media_type` ENUM('image','video') NOT NULL DEFAULT 'image', `file_path` VARCHAR(255) NOT NULL,
 `caption` VARCHAR(255) NULL, `alt_text` VARCHAR(255) NULL,
 `display_order` INT UNSIGNED NOT NULL DEFAULT 0, `is_primary` BOOLEAN NOT NULL DEFAULT FALSE,
 `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), KEY `idx_material_media_material_order` (`material_id`,`display_order`),
 CONSTRAINT `fk_material_media_material` FOREIGN KEY (`material_id`) REFERENCES `materials` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `material_references` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `material_id` BIGINT UNSIGNED NOT NULL,
 `source_title` VARCHAR(255) NOT NULL, `institution` VARCHAR(150) NULL,
 `publication_year` YEAR NULL, `page_number` VARCHAR(30) NULL, `notes` TEXT NULL,
 `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), KEY `idx_material_references_material` (`material_id`),
 CONSTRAINT `fk_material_references_material` FOREIGN KEY (`material_id`) REFERENCES `materials` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `material_reviews` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `material_id` BIGINT UNSIGNED NOT NULL,
 `reviewer_id` BIGINT UNSIGNED NOT NULL,
 `review_status` ENUM('approved','revision_requested') NOT NULL,
 `notes` TEXT NULL, `reviewed_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), KEY `idx_material_reviews_material_time` (`material_id`,`reviewed_at`),
 KEY `idx_material_reviews_reviewer` (`reviewer_id`),
 CONSTRAINT `fk_material_reviews_material` FOREIGN KEY (`material_id`) REFERENCES `materials` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT,
 CONSTRAINT `fk_material_reviews_reviewer` FOREIGN KEY (`reviewer_id`) REFERENCES `users` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `quizzes` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `category_id` BIGINT UNSIGNED NOT NULL,
 `created_by` BIGINT UNSIGNED NOT NULL, `title` VARCHAR(150) NOT NULL,
 `description` TEXT NULL, `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), KEY `idx_quizzes_category` (`category_id`), KEY `idx_quizzes_creator` (`created_by`),
 CONSTRAINT `fk_quizzes_category` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT,
 CONSTRAINT `fk_quizzes_creator` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `quiz_versions` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `quiz_id` BIGINT UNSIGNED NOT NULL,
 `version_number` INT UNSIGNED NOT NULL,
 `publication_status` ENUM('draft','published','retired') NOT NULL DEFAULT 'draft',
 `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, `published_at` TIMESTAMP NULL,
 PRIMARY KEY (`id`), UNIQUE KEY `uq_quiz_versions_number` (`quiz_id`,`version_number`),
 KEY `idx_quiz_versions_status` (`publication_status`),
 CONSTRAINT `fk_quiz_versions_quiz` FOREIGN KEY (`quiz_id`) REFERENCES `quizzes` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `questions` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `quiz_version_id` BIGINT UNSIGNED NOT NULL,
 `material_id` BIGINT UNSIGNED NULL, `media_id` BIGINT UNSIGNED NULL,
 `question_text` TEXT NOT NULL, `explanation` TEXT NULL, `display_order` INT UNSIGNED NOT NULL DEFAULT 0,
 `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), UNIQUE KEY `uq_questions_version_order` (`quiz_version_id`,`display_order`),
 KEY `idx_questions_material` (`material_id`), KEY `idx_questions_media` (`media_id`),
 CONSTRAINT `fk_questions_quiz_version` FOREIGN KEY (`quiz_version_id`) REFERENCES `quiz_versions` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT,
 CONSTRAINT `fk_questions_material` FOREIGN KEY (`material_id`) REFERENCES `materials` (`id`) ON UPDATE CASCADE ON DELETE SET NULL,
 CONSTRAINT `fk_questions_media` FOREIGN KEY (`media_id`) REFERENCES `material_media` (`id`) ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `question_options` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `question_id` BIGINT UNSIGNED NOT NULL,
 `option_text` TEXT NULL, `media_id` BIGINT UNSIGNED NULL,
 `is_correct` BOOLEAN NOT NULL DEFAULT FALSE, `display_order` INT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY (`id`), UNIQUE KEY `uq_question_options_order` (`question_id`,`display_order`),
 UNIQUE KEY `uq_question_options_question_id` (`question_id`,`id`), KEY `idx_question_options_media` (`media_id`),
 CONSTRAINT `chk_question_option_content` CHECK (`option_text` IS NOT NULL OR `media_id` IS NOT NULL),
 CONSTRAINT `fk_question_options_question` FOREIGN KEY (`question_id`) REFERENCES `questions` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT,
 CONSTRAINT `fk_question_options_media` FOREIGN KEY (`media_id`) REFERENCES `material_media` (`id`) ON UPDATE RESTRICT ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `user_material_progress` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `user_id` BIGINT UNSIGNED NOT NULL,
 `material_id` BIGINT UNSIGNED NOT NULL,
 `progress_status` ENUM('not_started','in_progress','completed') NOT NULL DEFAULT 'not_started',
 `first_opened_at` TIMESTAMP NULL, `completed_at` TIMESTAMP NULL,
 `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), UNIQUE KEY `uq_user_material_progress` (`user_id`,`material_id`),
 KEY `idx_user_material_progress_material` (`material_id`),
 CONSTRAINT `fk_user_material_progress_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT,
 CONSTRAINT `fk_user_material_progress_material` FOREIGN KEY (`material_id`) REFERENCES `materials` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `practice_sessions` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `user_id` BIGINT UNSIGNED NOT NULL,
 `material_id` BIGINT UNSIGNED NOT NULL, `practice_type` ENUM('camera','guided') NOT NULL,
 `assessment_status` ENUM('not_assessed','assessed') NOT NULL DEFAULT 'not_assessed',
 `started_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, `ended_at` TIMESTAMP NULL,
 `duration_seconds` INT UNSIGNED NULL, `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), KEY `idx_practice_sessions_user_time` (`user_id`,`started_at`),
 KEY `idx_practice_sessions_material` (`material_id`),
 CONSTRAINT `fk_practice_sessions_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT,
 CONSTRAINT `fk_practice_sessions_material` FOREIGN KEY (`material_id`) REFERENCES `materials` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `quiz_attempts` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `user_id` BIGINT UNSIGNED NOT NULL,
 `quiz_version_id` BIGINT UNSIGNED NOT NULL, `attempt_number` INT UNSIGNED NOT NULL,
 `attempt_status` ENUM('in_progress','completed','abandoned') NOT NULL DEFAULT 'in_progress',
 `total_questions` INT UNSIGNED NOT NULL DEFAULT 0, `correct_answers` INT UNSIGNED NOT NULL DEFAULT 0,
 `score` DECIMAL(5,2) NULL, `started_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 `completed_at` TIMESTAMP NULL, PRIMARY KEY (`id`),
 UNIQUE KEY `uq_quiz_attempt_user_version_number` (`user_id`,`quiz_version_id`,`attempt_number`),
 KEY `idx_quiz_attempts_version` (`quiz_version_id`), KEY `idx_quiz_attempts_user_time` (`user_id`,`started_at`),
 CONSTRAINT `chk_quiz_attempt_score` CHECK (`score` IS NULL OR (`score` >= 0 AND `score` <= 100)),
 CONSTRAINT `chk_quiz_attempt_correct_count` CHECK (`correct_answers` <= `total_questions`),
 CONSTRAINT `fk_quiz_attempts_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT,
 CONSTRAINT `fk_quiz_attempts_version` FOREIGN KEY (`quiz_version_id`) REFERENCES `quiz_versions` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `quiz_attempt_answers` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `attempt_id` BIGINT UNSIGNED NOT NULL,
 `question_id` BIGINT UNSIGNED NOT NULL, `selected_option_id` BIGINT UNSIGNED NULL,
 `is_correct` BOOLEAN NULL, `answered_at` TIMESTAMP NULL, PRIMARY KEY (`id`),
 UNIQUE KEY `uq_attempt_question` (`attempt_id`,`question_id`),
 KEY `idx_quiz_attempt_answers_question` (`question_id`),
 CONSTRAINT `fk_quiz_attempt_answers_attempt` FOREIGN KEY (`attempt_id`) REFERENCES `quiz_attempts` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT,
 CONSTRAINT `fk_quiz_attempt_answers_question` FOREIGN KEY (`question_id`) REFERENCES `questions` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT,
 CONSTRAINT `fk_quiz_attempt_answers_selected_option` FOREIGN KEY (`question_id`,`selected_option_id`) REFERENCES `question_options` (`question_id`,`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `admin_activity_logs` (
 `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `admin_id` BIGINT UNSIGNED NOT NULL,
 `action` VARCHAR(100) NOT NULL, `target_type` VARCHAR(100) NULL,
 `target_id` BIGINT UNSIGNED NULL, `description` TEXT NULL,
 `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (`id`), KEY `idx_admin_activity_admin_time` (`admin_id`,`created_at`),
 KEY `idx_admin_activity_target` (`target_type`,`target_id`),
 CONSTRAINT `fk_admin_activity_admin` FOREIGN KEY (`admin_id`) REFERENCES `users` (`id`) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

INSERT INTO `roles` (`name`,`description`) VALUES
 ('learner','Pengguna yang mempelajari materi IsyaratQu'),
 ('admin','Pengelola materi, kuis, pengguna, dan laporan')
ON DUPLICATE KEY UPDATE `description` = VALUES(`description`);

-- Verifikasi jumlah tabel dan role setelah script selesai.
SELECT COUNT(*) AS `jumlah_tabel`
FROM information_schema.tables
WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE';
SELECT `id`,`name`,`description` FROM `roles` ORDER BY `id`;

