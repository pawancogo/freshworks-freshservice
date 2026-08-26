class AddDeletedToDocumentTemplates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_sql = <<-SQL
      ALTER TABLE document_templates
        ADD COLUMN deleted tinyint(1) NOT NULL DEFAULT 0,
        ADD INDEX index_doc_templates_on_account_id_and_name (account_id, name)
    SQL
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end

  def self.down
    alter_sql = <<-SQL
      ALTER TABLE document_templates
        DROP INDEX index_doc_templates_on_account_id_and_name,
        DROP COLUMN deleted
    SQL
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end
end

