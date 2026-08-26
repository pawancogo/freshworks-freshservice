# frozen_string_literal: true
class AddIsAutoUpgradeDisabledToItilProbes < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE itil_probes ADD COLUMN is_auto_upgrade_disabled tinyint(2) NOT NULL DEFAULT 0;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE itil_probes DROP COLUMN is_auto_upgrade_disabled;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
