class CreateBusinessCalendarPolicies < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `business_calendar_policies` (
      `id` bigint unsigned NOT NULL AUTO_INCREMENT,
      `name` varchar(255) NOT NULL,
      `description` varchar(255),
      `position` smallint unsigned NOT NULL,
      `data` json,
      `module_type` tinyint NOT NULL,
      `business_calendar_id` bigint NOT NULL,
      `account_id` bigint NOT NULL,
      `workspace_id` int(11) NOT NULL DEFAULT 2,
      `created_at` datetime,
      `updated_at` datetime,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_on_account_id_name_module_type_workspace_id` (`account_id`, `name`, `module_type`, `workspace_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", { sql: create_table_sql, table_name: "business_calendar_policies" })
  end

  def self.down
    alter_table_sql = "DROP TABLE business_calendar_policies;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
