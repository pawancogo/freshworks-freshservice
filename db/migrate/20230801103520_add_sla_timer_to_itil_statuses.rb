# frozen_string_literal: true
class AddSlaTimerToItilStatuses < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    query = "ALTER TABLE `itil_statuses` ADD `sla_timer` TINYINT DEFAULT 1;" # default is on (1)
    MigrationTemplates.execute!('alter_table', { sql: query })
  end

  def self.down
    query = "ALTER TABLE `itil_statuses` DROP `sla_timer`;"
    MigrationTemplates.execute!("alter_table", { sql: query })
  end
end
