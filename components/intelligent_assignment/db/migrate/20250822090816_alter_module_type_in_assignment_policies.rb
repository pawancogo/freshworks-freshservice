# frozen_string_literal: true
class AlterModuleTypeInAssignmentPolicies < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql_update = <<~SQL
      DELETE FROM assignment_policies
      WHERE account_id IS NULL;
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql_update)

    sql = <<~SQL
      ALTER TABLE assignment_policies
        DROP PRIMARY KEY,
        ADD PRIMARY KEY (`id`, `account_id`),
        MODIFY COLUMN module_type TINYINT NOT NULL;
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = <<~SQL
      ALTER TABLE assignment_policies
        DROP PRIMARY KEY,
        ADD PRIMARY KEY (`id`),
        MODIFY COLUMN module_type TINYINT(1) NOT NULL DEFAULT 0;
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
