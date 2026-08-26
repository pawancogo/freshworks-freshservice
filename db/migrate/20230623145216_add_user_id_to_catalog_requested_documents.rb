class AddUserIdToCatalogRequestedDocuments < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "alter table catalog_requested_documents ADD COLUMN user_id bigint(20),
    ADD INDEX index_requested_doc_on_account_id_user_id (`account_id`, `user_id`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "alter table catalog_requested_documents DROP COLUMN user_id,
    DROP INDEX index_requested_doc_on_account_id_user_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
