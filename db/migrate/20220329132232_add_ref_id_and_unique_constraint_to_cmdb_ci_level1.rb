class AddRefIdAndUniqueConstraintToCmdbCiLevel1 < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE cmdb_ci_level_1_fields ADD COLUMN ref_id bigint(20) DEFAULT NULL,
                       ADD UNIQUE index_cmdb_ci_level_1_fields_on_account_id_string_ci_50_ref_id (`account_id`, `string_ci_50`, `ref_id`)"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    # add_index :cmdb_ci_level_1_fields, ["account_id", "ref_id", "string_ci_50"], name: :index_cmdb_ci_level_1_fields_on_account_id_ref_id_string_ci_50, unique: true
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_ci_level_1_fields DROP COLUMN ref_id,
                       DROP INDEX index_cmdb_ci_level_1_fields_on_account_id_string_ci_50_ref_id"
    # remove_index :cmdb_ci_level_1_fields, name: :index_cmdb_ci_level_1_fields_on_account_id_ref_id_string_ci_50
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
