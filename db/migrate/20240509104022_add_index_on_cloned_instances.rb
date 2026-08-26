class AddIndexOnClonedInstances < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cloned_instances
    ADD INDEX index_cloned_instances_on_parent_cloned_status (`parent_account_id`, `cloned_account_id`, `status`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cloned_instances
    DROP INDEX index_cloned_instances_on_parent_cloned_status;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
