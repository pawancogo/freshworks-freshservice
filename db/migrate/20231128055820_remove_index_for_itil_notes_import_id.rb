# frozen_string_literal: true
class RemoveIndexForItilNotesImportId < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = 'ALTER TABLE itil_notes DROP INDEX index_itil_notes_on_account_id_import_id;'
    schema_migration = ActiveRecord::Base.execute('SELECT * FROM schema_migrations WHERE version = 20230911091520;')
    column_exists = schema_migration.fetch_hash.present?
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql) if column_exists
  end

  def self.down
    alter_table_sql = 'ALTER TABLE itil_notes ADD INDEX index_itil_notes_on_account_id_import_id (account_id, import_id);'
    schema_migration = ActiveRecord::Base.execute('SELECT * FROM schema_migrations WHERE version = 20230911091520;')
    column_exists = schema_migration.fetch_hash.present?
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql) unless column_exists
  end
end
