
class CreateWorkspaceStrategies < ActiveRecord::Migration[6.1]
shard :none

  def self.up
    sql = 'CREATE TABLE `workspace_strategies` (
                `id` bigint(20) NOT NULL AUTO_INCREMENT,
                `account_id` bigint(20) NOT NULL,
                `workspace_id` int(11) NOT NULL,
                `strategy_type` tinyint DEFAULT 1,
                `meta_data` json NOT NULL,
                `created_at` datetime DEFAULT NULL,
                `updated_at` datetime DEFAULT NULL,
                PRIMARY KEY (`id`, `account_id`),
                UNIQUE KEY `index_workspace_strategies_on_acc_id_ws_id` (`account_id`, `workspace_id`)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'DROP TABLE workspace_strategies'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
