# frozen_string_literal: true
class AddSubflowDefIdToWorkflowNodes < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = <<-SQL
      ALTER TABLE workflow_nodes
      ADD COLUMN subflow_def_id bigint unsigned NULL AFTER wf_node,
      ADD COLUMN workflow_id bigint unsigned NULL AFTER subflow_def_id;
    SQL
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = <<-SQL
      ALTER TABLE workflow_nodes
      DROP COLUMN subflow_def_id,
      DROP COLUMN workflow_id;
    SQL
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
