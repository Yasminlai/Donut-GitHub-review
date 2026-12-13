CREATE TABLE IF NOT EXISTS categories (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 name VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL UNIQUE,
 suggest_percent TINYINT NOT NULL DEFAULT 70
);
CREATE TABLE IF NOT EXISTS category_seed_state (
 id TINYINT PRIMARY KEY
);
CREATE TABLE IF NOT EXISTS condition_rates (
 name VARCHAR(20) PRIMARY KEY,
 suggest_percent TINYINT NOT NULL
);
CREATE TABLE IF NOT EXISTS accounts (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 name VARCHAR(100) NOT NULL,
 email VARCHAR(254) NOT NULL UNIQUE,
 password_hash VARCHAR(200) NOT NULL,
 profile_image MEDIUMTEXT NULL,
 verified BOOLEAN NOT NULL DEFAULT FALSE,
 suspended BOOLEAN NOT NULL DEFAULT FALSE,
 deleted BOOLEAN NOT NULL DEFAULT FALSE,
 created_at DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
 last_login_at DATETIME NULL,
 role VARCHAR(12) NOT NULL DEFAULT 'STUDENT',
 code_hash VARCHAR(200),
 code_until DATETIME
);
CREATE TABLE IF NOT EXISTS sessions (
 token CHAR(64) PRIMARY KEY,
 account_id BIGINT NOT NULL REFERENCES accounts(id),
 expires_at DATETIME NOT NULL
);
CREATE TABLE IF NOT EXISTS listings (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 seller BIGINT NOT NULL REFERENCES accounts(id),
 title VARCHAR(120) NOT NULL,
 category VARCHAR(30) NOT NULL,
 condition_name VARCHAR(20) NOT NULL,
 description VARCHAR(2000) NOT NULL,
 meetup VARCHAR(120) NOT NULL,
 price DECIMAL(10,2) NOT NULL,
 image MEDIUMTEXT NOT NULL,
 status VARCHAR(16) NOT NULL DEFAULT 'Available',
 removed_by VARCHAR(16) NULL,
 reported BOOLEAN NOT NULL DEFAULT FALSE,
 created_at DATETIME NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS purchase_requests (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 listing_id BIGINT NOT NULL REFERENCES listings(id),
 buyer BIGINT NOT NULL REFERENCES accounts(id),
 price DECIMAL(10,2) NOT NULL,
 meetup VARCHAR(120) NOT NULL,
 payment VARCHAR(30) NOT NULL,
 request_title VARCHAR(120) NULL,
 request_category VARCHAR(30) NULL,
 request_condition VARCHAR(20) NULL,
 request_description VARCHAR(2000) NULL,
 request_image MEDIUMTEXT NULL,
 status VARCHAR(16) NOT NULL DEFAULT 'Pending',
 approved_at DATETIME NULL,
 rejected_at DATETIME NULL,
 stop_reason VARCHAR(200) NULL,
 stopped_by BIGINT NULL,
 stopped_at DATETIME NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS exchange_items (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 owner BIGINT NOT NULL REFERENCES accounts(id),
 title VARCHAR(120) NOT NULL,
 category VARCHAR(30) NOT NULL,
 condition_name VARCHAR(20) NOT NULL,
 description VARCHAR(2000) NOT NULL,
 image MEDIUMTEXT,
 removed BOOLEAN NOT NULL DEFAULT FALSE,
 removed_by VARCHAR(16) NULL,
 waiting BOOLEAN NOT NULL DEFAULT FALSE,
 cancelled BOOLEAN NOT NULL DEFAULT FALSE,
 recipient BIGINT REFERENCES accounts(id),
 contribution BIGINT UNIQUE REFERENCES exchange_items(id)
);


CREATE TABLE IF NOT EXISTS exchange_moderation_actions (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 exchange_item_id BIGINT NOT NULL,
 administrator_id BIGINT NOT NULL,
 action VARCHAR(16) NOT NULL DEFAULT 'Stopped',
 reason VARCHAR(200) NOT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 INDEX (exchange_item_id, id)
);

CREATE TABLE IF NOT EXISTS account_suspension_actions (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 account_id BIGINT NOT NULL,
 administrator_id BIGINT NOT NULL,
 reason VARCHAR(200) NOT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 INDEX (account_id, id)
);

CREATE TABLE IF NOT EXISTS listing_moderation_actions (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 listing_id BIGINT NOT NULL,
 listing_title VARCHAR(120) NOT NULL,
 administrator_id BIGINT NOT NULL,
 action VARCHAR(12) NOT NULL,
 reason VARCHAR(200) NOT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 INDEX (listing_id, id)
);

CREATE TABLE IF NOT EXISTS listing_reports (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 listing_id BIGINT NOT NULL,
 listing_title VARCHAR(120) NULL,
 reporter_id BIGINT NULL,
 reason VARCHAR(200) NOT NULL,
 status VARCHAR(16) NOT NULL DEFAULT 'Pending',
 review_note VARCHAR(200) NULL,
 reviewer_id BIGINT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 reviewed_at DATETIME NULL,
 INDEX (listing_id, status), INDEX (reporter_id, listing_id)
);

CREATE TABLE IF NOT EXISTS notifications (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 recipient BIGINT NOT NULL,
 request_id BIGINT,
 listing_action_id BIGINT NULL,
 exchange_action_id BIGINT NULL,
 report_id BIGINT NULL,
 message VARCHAR(300) NOT NULL,
 is_read BOOLEAN NOT NULL DEFAULT FALSE,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 INDEX (recipient, id)
);

CREATE TABLE IF NOT EXISTS saved_listings (
 account_id BIGINT NOT NULL,
 listing_id BIGINT NOT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (account_id, listing_id),
 FOREIGN KEY (account_id) REFERENCES accounts(id),
 FOREIGN KEY (listing_id) REFERENCES listings(id)
);

CREATE TABLE IF NOT EXISTS chats (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 user_one BIGINT NOT NULL, user_two BIGINT NOT NULL,
 kind VARCHAR(16) NOT NULL, context_id BIGINT NOT NULL, title VARCHAR(120) NOT NULL,
 UNIQUE KEY chat_key (user_one,user_two,kind,context_id)
);
CREATE TABLE IF NOT EXISTS chat_messages (
 id BIGINT AUTO_INCREMENT PRIMARY KEY, chat_id BIGINT NOT NULL, sender BIGINT NOT NULL,
 text VARCHAR(2000) NOT NULL, image MEDIUMTEXT NULL, is_read BOOLEAN NOT NULL DEFAULT FALSE,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, INDEX (chat_id,id),
 FOREIGN KEY (chat_id) REFERENCES chats(id)
);

CREATE TABLE IF NOT EXISTS exchange_matches (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 item_one BIGINT NOT NULL, item_two BIGINT NOT NULL,
 user_one BIGINT NOT NULL, user_two BIGINT NOT NULL,
 decision_one VARCHAR(12) NOT NULL DEFAULT 'Pending',
 decision_two VARCHAR(12) NOT NULL DEFAULT 'Pending',
 finished_one_at DATETIME NULL,
 finished_two_at DATETIME NULL,
 status VARCHAR(16) NOT NULL DEFAULT 'Pending',
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 INDEX (item_one, status), INDEX (item_two, status),
 FOREIGN KEY (item_one) REFERENCES exchange_items(id), FOREIGN KEY (item_two) REFERENCES exchange_items(id)
);

CREATE TABLE IF NOT EXISTS message_requests (
 user_one BIGINT NOT NULL, user_two BIGINT NOT NULL,
 sender BIGINT NOT NULL, status VARCHAR(16) NOT NULL DEFAULT 'Pending',
 PRIMARY KEY(user_one,user_two)
);
CREATE TABLE IF NOT EXISTS friendships (
 user_one BIGINT NOT NULL, user_two BIGINT NOT NULL,
 requester BIGINT NOT NULL, status VARCHAR(16) NOT NULL DEFAULT 'Pending',
 PRIMARY KEY(user_one,user_two)
);

CREATE TABLE IF NOT EXISTS support_verifications (
 token_hash CHAR(64) PRIMARY KEY,
 email VARCHAR(254) NOT NULL,
 code_hash VARCHAR(200) NOT NULL,
 expires_at DATETIME NOT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 attempts INT NOT NULL DEFAULT 0,
 INDEX (email, created_at)
);

CREATE TABLE IF NOT EXISTS support_tickets (
 id BIGINT AUTO_INCREMENT PRIMARY KEY,
 email VARCHAR(254) NOT NULL,
 subject VARCHAR(120) NOT NULL,
 message VARCHAR(2000) NOT NULL,
 status VARCHAR(16) NOT NULL DEFAULT 'Open',
 response VARCHAR(2000) NULL,
 responder_id BIGINT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 responded_at DATETIME NULL,
 INDEX (status, id)
);

CREATE TABLE IF NOT EXISTS pending_password_resets (
 token_hash CHAR(64) PRIMARY KEY,
 account_id BIGINT NULL,
 email VARCHAR(254) NOT NULL,
 code_hash VARCHAR(200) NOT NULL,
 expires_at DATETIME NOT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 attempts INT NOT NULL DEFAULT 0,
 INDEX (email, created_at)
);

CREATE TABLE IF NOT EXISTS pending_email_changes (
 account_id BIGINT PRIMARY KEY,
 new_email VARCHAR(254) NOT NULL,
 code_hash VARCHAR(200) NOT NULL,
 expires_at DATETIME NOT NULL,
 last_sent_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 attempts INT NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS pending_registrations (
 token_hash CHAR(64) PRIMARY KEY,
 account_id BIGINT NULL,
 email VARCHAR(254) NOT NULL,
 name VARCHAR(100) NOT NULL,
 password_hash VARCHAR(200) NOT NULL,
 code_hash VARCHAR(200) NOT NULL,
 expires_at DATETIME NOT NULL,
 last_sent_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 attempts INT NOT NULL DEFAULT 0,
 INDEX (email), INDEX (expires_at)
);
