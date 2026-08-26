# frozen_string_literal: true

class AddAvgAgentResponseTimeByBhrsToHelpdeskTicketStates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE helpdesk_ticket_states ADD COLUMN avg_agent_response_time_by_bhrs FLOAT DEFAULT NULL;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE helpdesk_ticket_states DROP COLUMN avg_agent_response_time_by_bhrs;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
