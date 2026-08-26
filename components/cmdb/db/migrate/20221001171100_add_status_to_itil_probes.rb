# frozen_string_literal: true
class AddStatusToItilProbes < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE itil_probes ADD status tinyint(4) NOT NULL DEFAULT 2'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE itil_probes DROP status'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
