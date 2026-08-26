class AddTemplateIdToCatalogItem < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE catalog_items ADD template_id bigint(20), ADD INDEX index_catalog_items_on_account_id_template_id (`account_id`, `template_id`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE catalog_items drop template_id, DROP INDEX index_catalog_items_on_account_id_template_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
