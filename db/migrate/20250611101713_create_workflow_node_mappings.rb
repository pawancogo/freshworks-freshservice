# frozen_string_literal: true
class CreateWorkflowNodeMappings < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = <<-SQL
      CREATE TABLE `workflow_node_mappings` (
        `id` bigint NOT NULL AUTO_INCREMENT,
        `account_id` bigint NOT NULL,
        `wf_node_id` bigint NOT NULL,
        `subflow_id` bigint NOT NULL,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`),
        UNIQUE KEY `index_on_account_id_subflow_id_wf_node_id` (`account_id`, `subflow_id`, `wf_node_id`),
        KEY `index_on_account_id_wf_node_id` (`account_id`, `wf_node_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_unicode_ci;
    SQL

    MigrationTemplates.execute!('create_table', {
      sql: alter_table_sql,
      table_name: 'workflow_node_mappings'
    })
  end

  def self.down
    drop_table :workflow_node_mappings
  end
end
