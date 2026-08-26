# frozen_string_literal: true

class AddSlaViolationFlagsToHelpdeskTicketStates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_ticket_states ADD COLUMN fr_response_sla_violated TINYINT(1) DEFAULT 0, ADD COLUMN sla_violated TINYINT(1) DEFAULT 0;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_ticket_states DROP COLUMN sla_violated, DROP COLUMN fr_response_sla_violated;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
