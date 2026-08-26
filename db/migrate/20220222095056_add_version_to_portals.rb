# frozen_string_literal: true

class AddVersionToPortals < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE portals ADD COLUMN version_id BIGINT(20) UNSIGNED DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE portals DROP column version_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
