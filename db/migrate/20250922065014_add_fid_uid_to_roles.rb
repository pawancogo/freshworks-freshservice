# frozen_string_literal: true
class AddFidUidToRoles < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE roles ADD COLUMN fid_uid varchar(255) DEFAULT NULL"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      puts "Exception occurred while adding column fid_uid in roles: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE roles DROP COLUMN fid_uid"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      puts "Exception occurred while dropping column fid_uid in roles: #{e.message}"
    end
  end
end

