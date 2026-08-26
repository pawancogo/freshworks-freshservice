class CreateSkills < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = 'CREATE TABLE `skills` (
              `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
              `intent` varchar(255),
              `entities` varchar(255),
              `account_id` bigint(20),
              `created_at` datetime NOT NULL,
              `updated_at` datetime NOT NULL,
              PRIMARY KEY (`id`, `account_id`),
              UNIQUE KEY `index_on_acc_id_intent_entities` (`account_id`, `intent`, `entities`)
           ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
           PARTITION BY HASH(account_id) PARTITIONS 128;'

    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'DROP TABLE skills'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
