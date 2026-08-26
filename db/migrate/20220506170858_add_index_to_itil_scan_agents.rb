class AddIndexToItilScanAgents < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_scan_agents
    ADD INDEX index_scan_agents_on_config_item_id_account_id_serial_number (`config_item_id`, `account_id`, `serial_number`),
    DROP INDEX index_scan_agents_on_account_and_single_access_token,
    DROP INDEX index_scan_agents_on_probe_id_and_account_id;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_scan_agents
    DROP INDEX index_scan_agents_on_config_item_id_account_id_serial_number,
    ADD INDEX index_scan_agents_on_account_and_single_access_token (`account_id`, `single_access_token`),
    ADD INDEX index_scan_agents_on_probe_id_and_account_id (`probe_id`, `account_id`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

end