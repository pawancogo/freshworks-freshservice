# frozen_string_literal: true
class AddD42ApplicationIdToCmdbContracts < ActiveRecord::Migration[6.1]
  shard :none

  # This migration adds a new column `d42_application_id` to the `cmdb_contracts` table.
  # The column is of type bigint(20), with a default value of NULL.
  def self.up
    sql_add_sw_column = 'ALTER TABLE cmdb_contracts ADD COLUMN d42_application_id bigint(20) DEFAULT NULL;'
    sql_add_index = 'ALTER TABLE cmdb_contracts ADD INDEX index_cmdb_contracts_on_account_id_d42_application_id (`account_id`, `d42_application_id`);'
    MigrationTemplates.execute!('alter_table', sql: sql_add_sw_column)
    MigrationTemplates.execute!('alter_table', sql: sql_add_index)
  end

  def self.down
    sql_remove_sw_column = 'ALTER TABLE cmdb_contracts DROP COLUMN d42_application_id;'
    sql_remove_index = 'ALTER TABLE cmdb_contracts DROP INDEX index_cmdb_contracts_on_account_id_d42_application_id;'
    MigrationTemplates.execute!('alter_table', sql: sql_remove_index)
    MigrationTemplates.execute!('alter_table', sql: sql_remove_sw_column)
  end
end
