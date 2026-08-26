class AddApiNameToDocumentTemplates < ActiveRecord::Migration[5.2]
  shard :none

    def self.up
      alter_table_sql = "ALTER TABLE document_templates add column api_name  varchar(255),
                                                        add column created_by bigint(20),
                                                        add column updated_by bigint(20),
                                                        add unique index index_doc_templates_on_acc_and_ws_and_api_name (account_id, workspace_id, api_name);"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    end

    def self.down
      alter_table_sql = "ALTER TABLE document_templates drop column api_name,
                                                        drop column created_by,
                                                        drop column updated_by,
                                                        drop index index_doc_templates_on_acc_and_ws_and_api_name;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end