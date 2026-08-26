class DeleteDescriptionColumnFromDepartmentForms < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE department_forms DROP COLUMN description;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE department_forms ADD COLUMN description varchar(255) DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
