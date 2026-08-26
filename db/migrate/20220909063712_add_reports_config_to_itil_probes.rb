class AddReportsConfigToItilProbes < ActiveRecord::Migration[5.2]

  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE itil_probes ADD COLUMN reports_configuration text'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE itil_probes DROP COLUMN reports_configuration'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
