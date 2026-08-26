# frozen_string_literal: true
class AlterItilTaskTable < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE itil_tasks ADD COLUMN parent_owner_id BIGINT(20) DEFAULT NULL, ADD COLUMN parent_group_id BIGINT(20) DEFAULT NULL, ADD COLUMN parent_status_id INTEGER(11) DEFAULT NULL, ADD COLUMN parent_workspace_id INTEGER(11) DEFAULT NULL;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE itil_tasks DROP COLUMN parent_owner_id, DROP COLUMN parent_group_id, DROP COLUMN parent_status_id, ADD COLUMN parent_workspace_id;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
