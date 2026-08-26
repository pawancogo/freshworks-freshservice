# frozen_string_literal: true

class AddColumnsToCmdbLevel0FieldAndCmdbLevel1Field < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql_level0_column = 'ALTER TABLE cmdb_ci_level_0_fields ADD COLUMN string_ci_51 VARCHAR(255) DEFAULT NULL, ADD COLUMN string_ci_52 VARCHAR(255) DEFAULT NULL, ADD COLUMN string_ci_53 VARCHAR(255) DEFAULT NULL, ADD COLUMN string_ci_54 VARCHAR(255) DEFAULT NULL, ADD COLUMN string_ci_55 VARCHAR(255) DEFAULT NULL;'
    alter_table_sql_level1_column = 'ALTER TABLE cmdb_ci_level_1_fields ADD COLUMN string_ci_51 VARCHAR(255) DEFAULT NULL, ADD COLUMN string_ci_52 VARCHAR(255) DEFAULT NULL, ADD COLUMN string_ci_53 VARCHAR(255) DEFAULT NULL, ADD COLUMN string_ci_54 VARCHAR(255) DEFAULT NULL, ADD COLUMN string_ci_55 VARCHAR(255) DEFAULT NULL, ADD COLUMN string_ci_56 VARCHAR(255) DEFAULT NULL, ADD UNIQUE index_cmdb_ci_level_1_fields_on_string_ci_51_account_id_ref_id(`string_ci_51`, `account_id`, `ref_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_level0_column)
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_level1_column)
  end

  def self.down
    alter_table_sql_level0_column = 'ALTER TABLE cmdb_ci_level_0_fields DROP COLUMN string_ci_51, DROP COLUMN string_ci_52, DROP COLUMN string_ci_53, DROP COLUMN string_ci_54, DROP COLUMN string_ci_55;'
    alter_table_sql_level1_column = 'ALTER TABLE cmdb_ci_level_1_fields DROP INDEX index_cmdb_ci_level_1_fields_on_string_ci_51_account_id_ref_id, DROP COLUMN string_ci_51, DROP COLUMN string_ci_52, DROP COLUMN string_ci_53, DROP COLUMN string_ci_54, DROP COLUMN string_ci_55, DROP COLUMN string_ci_56;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_level0_column)
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_level1_column)
  end
end
