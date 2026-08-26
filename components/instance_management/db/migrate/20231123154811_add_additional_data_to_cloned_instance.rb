class AddAdditionalDataToClonedInstance < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cloned_instances add column additional_data json DEFAULT NULL"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
     alter_table_sql = "ALTER TABLE cloned_instances drop column additional_data"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
