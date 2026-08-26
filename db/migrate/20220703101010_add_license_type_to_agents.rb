class AddLicenseTypeToAgents < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE `agents` ADD COLUMN license_type INTEGER(1) unsigned NOT NULL default 1"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE `agents` DROP COLUMN license_type;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
