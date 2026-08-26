
class CreateWorkspaceSharedSettings < ActiveRecord::Migration[6.1]
shard :none

  def self.up
    sql = "CREATE TABLE `workspace_shared_settings` (
                `id` bigint(20) NOT NULL AUTO_INCREMENT,
                `account_id` bigint(20) NOT NULL,
                `workspace_id` int(11) NOT NULL,
                `setting_type_id` smallint NOT NULL,
                `setting_id` bigint(20) NOT NULL,
                `created_by` bigint(20) NOT NULL,
                `created_at` datetime DEFAULT NULL,
                `updated_at` datetime DEFAULT NULL,
                PRIMARY KEY (`id`, `account_id`),
                UNIQUE KEY `index_ws_shared_stg_on_acc_id_ws_id_stg_type_id_stg_id` (`account_id`, `workspace_id`, `setting_type_id`, `setting_id`)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'DROP TABLE workspace_shared_settings'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
