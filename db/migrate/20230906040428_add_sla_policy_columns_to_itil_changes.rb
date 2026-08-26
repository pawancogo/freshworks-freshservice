class AddSlaPolicyColumnsToItilChanges < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE `itil_changes` 
                      ADD COLUMN `due_by` DATETIME, 
                      ADD COLUMN `is_escalated` BOOLEAN NOT NULL DEFAULT 0,
                      ADD COLUMN `business_calendar_id` BIGINT,
                      ADD COLUMN `sla_policy_id` BIGINT,
                      ADD COLUMN `manual_dueby` TINYINT(1) NOT NULL DEFAULT 0,
                      ADD COLUMN `escalation_level` TINYINT;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end

  def self.down
    alter_table_sql = "ALTER TABLE `itil_changes` 
                      DROP COLUMN `due_by`, 
                      DROP COLUMN `is_escalated`,
                      DROP COLUMN `business_calendar_id`,
                      DROP COLUMN `sla_policy_id`,
                      DROP COLUMN `manual_dueby`,
                      DROP COLUMN `escalation_level`;"

    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
