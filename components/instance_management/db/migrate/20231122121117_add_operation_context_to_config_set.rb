# frozen_string_literal: true

class AddOperationContextToConfigSet < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE config_sets ADD COLUMN operation_context tinyint DEFAULT 0 NOT NULL'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE config_sets DROP COLUMN operation_context'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
