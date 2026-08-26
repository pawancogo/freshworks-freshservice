# frozen_string_literal: true
class AddParentToInstanceConfiguration < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE instance_configurations
      add column parent_entity_api_name  varchar(255),
      add column parent_ws_api_name varchar(255),
      add column parent_module_type varchar(255),
      add column visible boolean DEFAULT true;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE instance_configurations
      drop column parent_entity_api_name,
      drop column parent_ws_api_name,
      drop column parent_module_type,
      drop column visible;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
