# frozen_string_literal: true
class AddDurationAdditionalDataToConfigSetItems < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE config_set_items ADD duration decimal(10, 2) DEFAULT 0.0, ADD pass integer DEFAULT 0, ADD additional_data JSON'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE config_set_items DROP COLUMN duration, DROP COLUMN pass, DROP COLUMN additional_data'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
