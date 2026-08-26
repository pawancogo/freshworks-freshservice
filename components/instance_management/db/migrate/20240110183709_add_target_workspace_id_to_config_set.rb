# frozen_string_literal: true
class AddTargetWorkspaceIdToConfigSet < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE config_sets ADD COLUMN target_workspace_id bigint(20) NULL'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE config_sets DROP COLUMN target_workspace_id'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
