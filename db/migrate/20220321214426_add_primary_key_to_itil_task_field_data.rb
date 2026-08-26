class AddPrimaryKeyToItilTaskFieldData < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_task_field_data DROP INDEX index_itil_task_field_data_id, ADD PRIMARY KEY(id, account_id);"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_task_field_data ADD INDEX index_itil_task_field_data_id(id), DROP PRIMARY KEY;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
