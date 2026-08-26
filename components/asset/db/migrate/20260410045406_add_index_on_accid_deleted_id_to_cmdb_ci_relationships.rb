class AddIndexOnAccidDeletedIdToCmdbCiRelationships < ActiveRecord::Migration[6.1]
  shard :none
  def self.Up
    alter_table_sql = 'ALTER TABLE cmdb_ci_relationships ADD INDEX idx_acc_id_del_id_desc (account_id, deleted, id DESC);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE cmdb_ci_relationships DROP INDEX idx_acc_id_del_id_desc;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
