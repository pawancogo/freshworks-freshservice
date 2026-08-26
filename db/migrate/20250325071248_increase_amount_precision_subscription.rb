class IncreaseAmountPrecisionSubscription < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql_modify_column = "ALTER TABLE subscriptions MODIFY amount decimal(16,2);"
    MigrationTemplates.execute!("alter_table", sql: sql_modify_column)
  end

  def self.down
    sql_modify_column = "ALTER TABLE subscriptions MODIFY amount decimal(10,2);"
    MigrationTemplates.execute!("alter_table", sql: sql_modify_column)
  end
end
