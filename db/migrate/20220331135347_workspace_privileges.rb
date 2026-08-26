class WorkspacePrivileges < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `workspace_privileges` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `workspace_id` int(11) NOT NULL,
      `user_id` bigint(20) NOT NULL,
      `privileges_adv` text COLLATE utf8_unicode_ci,
      `scopes` bigint(20) DEFAULT 0,
      `leader` tinyint(1) NOT NULL DEFAULT '0',
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_workspace_privileges_on_account_id_workspace_id_user_id` (`account_id`,`workspace_id`,`user_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", {
        sql: create_table_sql,
        table_name: "workspace_privileges"
    })
  end

  def self.down
    alter_table_sql = "DROP TABLE workspace_privileges;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
