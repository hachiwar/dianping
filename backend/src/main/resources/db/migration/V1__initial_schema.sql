CREATE TABLE `coupon` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `category` varchar(255) DEFAULT NULL,
  `coupon_amount` int NOT NULL,
  `coupon_name` varchar(255) NOT NULL,
  `expire_time` datetime(6) DEFAULT NULL,
  `max_amount` decimal(19,2) DEFAULT NULL,
  `min_amount` decimal(19,2) DEFAULT NULL,
  `shop_id` bigint DEFAULT NULL,
  `source` varchar(32) DEFAULT NULL,
  `type` varchar(255) NOT NULL,
  `user_id` bigint NOT NULL,
  `coupon_value` decimal(19,2) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_coupon_user_source` (`user_id`,`source`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `invitation_record` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `invitee_id` bigint NOT NULL,
  `invitee_name` varchar(255) NOT NULL,
  `order_time` datetime(6) NOT NULL,
  `price` decimal(38,2) NOT NULL,
  `user_id` bigint NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_invitation_invitee` (`user_id`,`invitee_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `invitation_reward` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `coupon_id` bigint NOT NULL,
  `invitee_id` bigint NOT NULL,
  `total_count` bigint NOT NULL,
  `user_id` bigint NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `merchant` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `address` varchar(255) NOT NULL,
  `avg_price` float NOT NULL,
  `business_hours` varchar(255) NOT NULL,
  `category` varchar(255) NOT NULL,
  `cover_url` varchar(255) NOT NULL,
  `description` varchar(1000) NOT NULL,
  `latitude` double DEFAULT NULL,
  `longitude` double DEFAULT NULL,
  `merchant_name` varchar(255) NOT NULL,
  `merchant_name_pinyin` varchar(255) NOT NULL,
  `photo_urls` varchar(255) NOT NULL,
  `rating` float NOT NULL,
  `telephone` varchar(255) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `order_notification` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `content` varchar(500) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `order_id` bigint NOT NULL,
  `user_id` bigint NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_order_notification_order` (`order_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `orders` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `best_coupon_id` bigint DEFAULT NULL,
  `business_name` varchar(255) NOT NULL,
  `business_no` varchar(32) NOT NULL,
  `create_time` datetime(6) NOT NULL,
  `final_price` decimal(19,2) NOT NULL,
  `idempotency_key` varchar(64) NOT NULL,
  `original_price` decimal(19,2) NOT NULL,
  `package_id` bigint NOT NULL,
  `status` varchar(255) NOT NULL,
  `user_id` bigint NOT NULL,
  `voucher_code` varchar(32) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_order_business_no` (`business_no`),
  UNIQUE KEY `uk_order_user_idempotency` (`user_id`,`idempotency_key`),
  UNIQUE KEY `uk_order_voucher_code` (`voucher_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `outbox_event` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `business_id` bigint NOT NULL,
  `event_type` varchar(255) NOT NULL,
  `message_id` varchar(255) NOT NULL,
  `occurred_at` datetime(6) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKs2u0q9hhilxouu3figqhr236p` (`message_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `packages` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `description` varchar(255) NOT NULL,
  `image_url` varchar(255) DEFAULT NULL,
  `merchant_id` bigint NOT NULL,
  `original_price` decimal(19,2) DEFAULT NULL,
  `price` decimal(19,2) NOT NULL,
  `sales` int NOT NULL,
  `stock` int NOT NULL DEFAULT '100',
  `title` varchar(255) NOT NULL,
  `version` bigint DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `processed_message` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `message_id` varchar(255) NOT NULL,
  `processed_at` datetime(6) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKrh70hbvnpub59f9lw7stsfq8j` (`message_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `review` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `comment` varchar(255) NOT NULL,
  `create_time` datetime(6) NOT NULL,
  `merchantid` bigint NOT NULL,
  `parentid` bigint DEFAULT NULL,
  `rating` double NOT NULL,
  `userid` bigint NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `search_history` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `created_time` datetime(6) NOT NULL,
  `keyword` varchar(255) NOT NULL,
  `user_id` bigint NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `user` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `encrypted_password` varchar(255) NOT NULL,
  `invitation_code` varchar(255) NOT NULL,
  `inviter_id` bigint DEFAULT NULL,
  `order_count` int NOT NULL,
  `username` varchar(255) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UK20c9lmye1bqa73puwtgfitk77` (`invitation_code`),
  UNIQUE KEY `UK5c856itaihtmi69ni04cmpc4m` (`username`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
