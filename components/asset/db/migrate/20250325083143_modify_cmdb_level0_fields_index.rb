# frozen_string_literal: true
class ModifyCmdbLevel0FieldsIndex < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql_remove_level0_column_constraint = 'ALTER TABLE cmdb_ci_level_0_fields DROP INDEX index_level_0_fields_on_account_id_and_roots_ref_id;'
    alter_table_sql_add_level0_column_constraint = 'ALTER TABLE cmdb_ci_level_0_fields ADD INDEX index_level_0_fields_on_account_id_roots_ref_id_string_ci_02(`account_id`,`roots_ref_id`, `string_ci_02`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_remove_level0_column_constraint)
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_add_level0_column_constraint)
  end

  def self.down
    alter_table_sql_add_level0_column_constraint = 'ALTER TABLE cmdb_ci_level_0_fields ADD INDEX index_level_0_fields_on_account_id_and_roots_ref_id(`account_id`,`roots_ref_id`);'
    alter_table_sql_remove_level0_column_constraint = 'ALTER TABLE cmdb_ci_level_0_fields DROP INDEX index_level_0_fields_on_account_id_roots_ref_id_string_ci_02;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_add_level0_column_constraint)
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql_remove_level0_column_constraint)
  end
end
