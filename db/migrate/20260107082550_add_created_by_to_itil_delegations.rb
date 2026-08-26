# frozen_string_literal: true

class AddCreatedByToItilDelegations < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE itil_delegations ADD COLUMN created_by bigint(20);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_delegations DROP COLUMN created_by;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end

