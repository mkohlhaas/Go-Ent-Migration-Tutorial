-- Add column "published" to table: "blogs" with default and backfill
ALTER TABLE `blogs` ADD COLUMN `published` boolean NOT NULL DEFAULT 1;

-- Backfill: mark all existing posts as published
UPDATE `blogs` SET `published` = 1 WHERE `published` IS NULL;
