# frozen_string_literal: true
class AddD42VendorIdToCmdbContracts < ActiveRecord::Migration[6.1]
  shard :none

  # This migration adds a new column `d42_vendor_id` to the `cmdb_contracts` table.
  # The column is of type bigint(20), with a default value of NULL.
  def self.up
    sql_add_column = 'ALTER TABLE cmdb_contracts ADD COLUMN d42_vendor_id bigint(20) DEFAULT NULL;'
    sql_add_index = 'ALTER TABLE cmdb_contracts ADD INDEX index_cmdb_contracts_on_account_id_d42_vendor_id (`account_id`, `d42_vendor_id`);'
    MigrationTemplates.execute!('alter_table', sql: sql_add_column)
    MigrationTemplates.execute!('alter_table', sql: sql_add_index)
  end

  def self.down
    sql_remove_column = 'ALTER TABLE cmdb_contracts DROP COLUMN d42_vendor_id;'
    sql_remove_index = 'ALTER TABLE cmdb_contracts DROP INDEX index_cmdb_contracts_on_account_id_d42_vendor_id;'
    MigrationTemplates.execute!('alter_table', sql: sql_remove_index)
    MigrationTemplates.execute!('alter_table', sql: sql_remove_column)
  end
end
