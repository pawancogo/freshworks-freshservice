# frozen_string_literal: true
class AddLookupToCmdbCiLevel0 < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE cmdb_ci_level_0_fields
                        ADD COLUMN lf_bigint_ci_01 bigint(20)  DEFAULT NULL,
                        ADD COLUMN lf_bigint_ci_02 bigint(20)  DEFAULT NULL,
                        ADD COLUMN lf_bigint_ci_03 bigint(20)  DEFAULT NULL,
                        ADD COLUMN lf_bigint_ci_04 bigint(20)  DEFAULT NULL,
                        ADD COLUMN lf_bigint_ci_05 bigint(20)  DEFAULT NULL,
                        ADD COLUMN lf_bigint_ci_06 bigint(20)  DEFAULT NULL,
                        ADD COLUMN lf_bigint_ci_07 bigint(20)  DEFAULT NULL"

    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_ci_level_0_fields
                        DROP COLUMN lf_bigint_ci_01,
                        DROP COLUMN lf_bigint_ci_02,
                        DROP COLUMN lf_bigint_ci_03,
                        DROP COLUMN lf_bigint_ci_04,
                        DROP COLUMN lf_bigint_ci_05,
                        DROP COLUMN lf_bigint_ci_06,
                        DROP COLUMN lf_bigint_ci_07"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
