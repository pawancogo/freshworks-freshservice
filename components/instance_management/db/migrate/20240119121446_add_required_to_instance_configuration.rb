# frozen_string_literal: true
class AddRequiredToInstanceConfiguration < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE instance_configurations
      add column required boolean DEFAULT false;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE instance_configurations
      drop column required;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
