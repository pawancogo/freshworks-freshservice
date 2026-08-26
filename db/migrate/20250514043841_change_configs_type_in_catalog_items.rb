class ChangeConfigsTypeInCatalogItems < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE catalog_items MODIFY COLUMN configs MEDIUMTEXT NULL"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE catalog_items MODIFY COLUMN configs TEXT NULL;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end