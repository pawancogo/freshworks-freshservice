class ChangeColumnTypeOfVersionColumn < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    sql = "ALTER TABLE service_forms MODIFY COLUMN version INT unsigned DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: sql)

    sql = "ALTER TABLE catalog_items MODIFY COLUMN version INT unsigned DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: sql)
  end

  def self.down
    sql = "ALTER TABLE service_forms MODIFY COLUMN version smallint(5) unsigned DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: sql)

    sql = "ALTER TABLE catalog_items MODIFY COLUMN version smallint(5) unsigned DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: sql)
  end
end