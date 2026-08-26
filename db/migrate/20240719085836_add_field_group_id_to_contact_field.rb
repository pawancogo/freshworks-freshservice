class AddFieldGroupIdToContactField < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE contact_fields ADD user_field_group_id bigint(20);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE contact_fields drop user_field_group_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
