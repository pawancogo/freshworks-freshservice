class UpdateSlaPoliciesColumns < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    update_column_sql = "ALTER TABLE sla_policies
    MODIFY COLUMN id bigint(20) unsigned NOT NULL AUTO_INCREMENT, MODIFY COLUMN policy_type tinyint unsigned NOT NULL DEFAULT 0";
    MigrationTemplates.execute!('alter_table', sql: update_column_sql)
  end

  def self.down
    rollback_update_column_sql = "ALTER TABLE sla_policies
    MODIFY COLUMN id bigint(20) NOT NULL AUTO_INCREMENT, MODIFY COLUMN policy_type tinyint(1) unsigned NOT NULL DEFAULT 0"
    MigrationTemplates.execute!('alter_table', sql: rollback_update_column_sql)
  end
end
