class CreateTrialSubscriptions < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `trial_subscriptions` (
    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
    `ends_at` datetime NOT NULL,
    `from_plan` tinyint(4) UNSIGNED NOT NULL,
    `trial_plan` tinyint(4) UNSIGNED NOT NULL,
    `result_plan` tinyint(4) UNSIGNED DEFAULT NULL,
    `actor_id` bigint(20) NOT NULL,
    `account_id` bigint(20) NOT NULL,
    `status` tinyint(4) UNSIGNED NOT NULL,
    `result` tinyint(4) UNSIGNED DEFAULT NULL,
    `created_at` datetime NOT NULL,
    `updated_at` datetime NOT NULL,
    PRIMARY KEY (`id`),
    KEY `index_trial_subscriptions_on_account_id_and_status` (`account_id`,`status`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"

    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'trial_subscriptions' })
  end

  def self.down
    drop_table :trial_subscriptions
  end
end
