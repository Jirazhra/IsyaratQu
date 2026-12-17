USE isyaratqu;

CREATE TABLE IF NOT EXISTS user_tokens (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id BIGINT UNSIGNED NOT NULL,

    token_hash CHAR(64)
        CHARACTER SET ascii
        COLLATE ascii_bin NOT NULL,

    expires_at DATETIME NOT NULL,
    revoked_at DATETIME NULL,
    last_used_at DATETIME NULL,

    ip_address VARCHAR(45) NULL,
    user_agent VARCHAR(512) NULL,

    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (id),

    UNIQUE KEY uq_user_tokens_token_hash (token_hash),

    KEY idx_user_tokens_user_id (user_id),
    KEY idx_user_tokens_expires_at (expires_at),

    KEY idx_user_tokens_user_status_expiry (
        user_id,
        revoked_at,
        expires_at
    ),

    CONSTRAINT fk_user_tokens_user
        FOREIGN KEY (user_id)
        REFERENCES users (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE

) ENGINE=InnoDB
  DEFAULT CHARACTER SET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci;