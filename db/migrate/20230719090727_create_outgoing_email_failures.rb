class CreateOutgoingEmailFailures < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `outgoing_email_failures` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `failable_id` bigint(20) DEFAULT NULL,
      `failable_type` varchar(255) DEFAULT NULL,
      `email_type` int(11) DEFAULT NULL,
      `email` varchar(255) DEFAULT NULL,
      `failure_reason` varchar(255) DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`),
      KEY `index_outgoing_email_failures_on_acc_id_and_failable` (`account_id`,`failable_id`,`failable_type`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", { sql: create_table_sql, table_name: "outgoing_email_failures"})
  end

  def self.down
    alter_table_sql = "DROP TABLE outgoing_email_failures;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end

end
