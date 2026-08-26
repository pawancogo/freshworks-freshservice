class AddAdditionalInfoToCmdbRelationshipTypes < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    query = "ALTER TABLE cmdb_relationship_types ADD COLUMN additional_info text"
    MigrationTemplates.execute!("alter_table", sql: query)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_relationship_types DROP additional_info"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
