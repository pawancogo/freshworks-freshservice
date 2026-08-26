class IncreaseColumnSizeVaRules < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_sql = "ALTER TABLE va_rules MODIFY action_data MEDIUMTEXT"
    MigrationTemplates.execute!("alter_table", sql: alter_sql)
  end

  def self.down
    alter_sql = "ALTER TABLE va_rules MODIFY action_data TEXT"
    MigrationTemplates.execute!("alter_table", sql: alter_sql)
  end
end
