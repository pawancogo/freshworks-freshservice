# frozen_string_literal: true
class AddIndexToClonedInstances < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE cloned_instances add index index_cloned_instances_on_cloned_account_id(cloned_account_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE config_sets drop index index_cloned_instances_on_cloned_account_id'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
