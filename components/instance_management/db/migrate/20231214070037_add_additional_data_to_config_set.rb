# frozen_string_literal: true
class AddAdditionalDataToConfigSet < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE config_sets add column additional_data json DEFAULT NULL;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE config_sets drop column additional_data;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
