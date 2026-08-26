
class AddModeToAccounts < ActiveRecord::Migration[6.1]
shard :none

  def self.up
    sql = "ALTER TABLE accounts ADD COLUMN mode smallint DEFAULT 1;"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = "ALTER TABLE accounts DROP COLUMN mode"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
