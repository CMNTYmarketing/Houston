-- ═══════════════════════════════════════════════════════════════════
-- HOUSTON — drop this into HeidiSQL against the Qbox_8BADEE database.
-- (Houston also creates these tables itself on first start, so this
-- file is a mirror/backup — running it twice is harmless.)
-- ═══════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS houston_players (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,          -- the permanent city ID
    license VARCHAR(64) NOT NULL UNIQUE,
    discord VARCHAR(32) DEFAULT NULL,
    steam VARCHAR(32) DEFAULT NULL,
    name VARCHAR(64) DEFAULT NULL,
    char_name VARCHAR(64) DEFAULT NULL,
    avatar_url VARCHAR(255) DEFAULT NULL,
    play_minutes INT NOT NULL DEFAULT 0,
    first_seen TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
    last_seen TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    KEY idx_discord (discord),
    KEY idx_name (name)
) AUTO_INCREMENT=100 CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS houston_staff (
    player_id INT NOT NULL PRIMARY KEY,
    team VARCHAR(32) NOT NULL DEFAULT 'Tickets',
    role VARCHAR(32) NOT NULL DEFAULT 'Member',
    level TINYINT NOT NULL DEFAULT 4,
    perms TEXT,
    added_by INT DEFAULT NULL,
    updated_at TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS houston_warnings (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    player_id INT NOT NULL,
    staff_id INT NOT NULL,
    reason TEXT NOT NULL,
    clip VARCHAR(255) DEFAULT NULL,
    created_at TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
    KEY idx_player (player_id)
) CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS houston_bans (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    player_id INT NOT NULL,
    license VARCHAR(64) DEFAULT NULL,
    discord VARCHAR(32) DEFAULT NULL,
    steam VARCHAR(32) DEFAULT NULL,
    reason VARCHAR(32) NOT NULL,
    detail TEXT,
    expires_at DATETIME DEFAULT NULL,                    -- NULL = permanent
    banned_by INT DEFAULT NULL,
    active TINYINT NOT NULL DEFAULT 1,
    unbanned_by INT DEFAULT NULL,
    unbanned_at DATETIME DEFAULT NULL,
    created_at TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
    KEY idx_player (player_id),
    KEY idx_active (active)
) CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS houston_logs (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    actor_id INT DEFAULT NULL,
    actor_name VARCHAR(64) DEFAULT NULL,
    action VARCHAR(32) NOT NULL,
    target_id INT DEFAULT NULL,
    target_name VARCHAR(64) DEFAULT NULL,
    details TEXT,
    created_at TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
    KEY idx_actor (actor_id),
    KEY idx_target (target_id),
    KEY idx_action (action)
) CHARSET=utf8mb4;
