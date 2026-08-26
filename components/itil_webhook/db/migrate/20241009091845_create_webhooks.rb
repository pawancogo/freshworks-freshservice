class CreateWebhooks < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `webhooks` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `webhook_id` BIGINT(20) DEFAULT NULL,
  `account_id` BIGINT(20) NOT NULL,
  `workspace_id` BIGINT(20) NOT NULL,
  `created_by` BIGINT(20) NOT NULL,
  `payload_type` TINYINT(2) NOT NULL,
  `payload_subtype` TINYINT(2) DEFAULT NULL,
  `dispatcher_rule_mapping_id` BIGINT(20) DEFAULT NULL,
  `subscription_url` VARCHAR(510) NOT NULL,
  `secret` VARCHAR(255) NOT NULL,
  `active` TINYINT(1) NOT NULL DEFAULT '0',
  `deleted` TINYINT(1) DEFAULT '0',
  `created_at` datetime NOT NULL,
  `updated_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `unique_webhook` (`id`, `webhook_id`, `account_id`, `workspace_id`)
  );"
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'webhooks' })
  end

  def self.down
    alter_table_sql = 'DROP TABLE webhooks;'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
