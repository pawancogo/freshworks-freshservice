# frozen_string_literal: true
class ChangeTypeOfDependencyConfigSetItems < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    sql = 'ALTER TABLE config_set_items MODIFY COLUMN dependency tinyint DEFAULT 0;'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE config_set_items MODIFY COLUMN dependency boolean DEFAULT false;'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
