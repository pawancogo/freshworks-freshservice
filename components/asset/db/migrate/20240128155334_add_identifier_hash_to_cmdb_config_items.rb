# frozen_string_literal: true

class AddIdentifierHashToCmdbConfigItems < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE cmdb_config_items ADD COLUMN identifier_hash VARCHAR(32) DEFAULT NULL, ADD UNIQUE index_cmdb_config_items_on_account_id_and_identifier_hash(`account_id`, `identifier_hash`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE cmdb_config_items DROP INDEX index_cmdb_config_items_on_account_id_and_identifier_hash, DROP COLUMN identifier_hash;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
