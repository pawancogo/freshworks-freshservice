class AddAutoUpgradeColumnToItilScanAgents < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE itil_scan_agents ADD COLUMN auto_upgrade_status TINYINT(4) UNSIGNED DEFAULT 1;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE itil_scan_agents DROP COLUMN auto_upgrade_status;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
