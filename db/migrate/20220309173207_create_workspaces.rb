
class CreateWorkspaces < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `workspaces` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `name` varchar(255) NOT NULL,
      `display_id` int(11) NOT NULL,
      `description` varchar(2000) DEFAULT NULL,
      `primary` tinyint(1) DEFAULT false,
      `restricted` tinyint(1) DEFAULT false,
      `template_type` tinyint(4) UNSIGNED NOT NULL,
      `state` tinyint(4) UNSIGNED DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      `preferences` mediumtext COLLATE utf8_unicode_ci,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_workspaces_on_account_id_and_display_id` (`account_id`,`display_id`),
      UNIQUE KEY `index_workspaces_on_account_and_name` (`account_id`,`name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", {
                                  sql: create_table_sql,
                                  table_name: "workspaces"
    })
  end

  def self.down
    alter_table_sql = "DROP TABLE workspaces;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
