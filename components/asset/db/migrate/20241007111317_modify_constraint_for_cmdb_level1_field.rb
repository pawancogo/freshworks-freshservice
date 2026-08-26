# frozen_string_literal: true

class ModifyConstraintForCmdbLevel1Field < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql_remove_level1_column_constraint = 'ALTER TABLE cmdb_ci_level_1_fields DROP INDEX index_cmdb_ci_level_1_fields_on_string_ci_51_account_id_ref_id;'
    alter_table_sql_add_level1_column_constraint = 'ALTER TABLE cmdb_ci_level_1_fields ADD UNIQUE index_cmdb_ci_level_1_fields_on_string_ci_51_account_id(`string_ci_51`, `account_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_remove_level1_column_constraint)
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_add_level1_column_constraint)
  end

  def self.down
    alter_table_sql_remove_level1_column_constraint = 'ALTER TABLE cmdb_ci_level_1_fields DROP INDEX index_cmdb_ci_level_1_fields_on_string_ci_51_account_id;'
    alter_table_sql_add_level1_column_constraint = 'ALTER TABLE cmdb_ci_level_1_fields ADD UNIQUE index_cmdb_ci_level_1_fields_on_string_ci_51_account_id_ref_id(`string_ci_51`, `account_id`, `ref_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_remove_level1_column_constraint)
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_add_level1_column_constraint)
  end
end
