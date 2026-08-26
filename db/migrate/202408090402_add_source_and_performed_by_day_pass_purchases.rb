class AddSourceAndPerformedByDayPassPurchases < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    sql_add_columns = "ALTER TABLE day_pass_purchases ADD COLUMN source INTEGER(11), ADD COLUMN performed_by bigint(20)"

     MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end

  def self.down
    sql_delete_columns = "ALTER TABLE day_pass_purchases DROP COLUMN source, DROP COLUMN performed_by"
    
    MigrationTemplates.execute!("alter_table", sql: sql_delete_columns)
  end
end
