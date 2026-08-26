class AddImportIdAndIndexForItilNotes < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE itil_notes ADD COLUMN import_id bigint(20),
                                              ADD INDEX index_itil_notes_on_account_id_import_id (account_id, import_id);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_notes DROP COLUMN import_id,
                                              DROP INDEX index_itil_notes_on_account_id_import_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
