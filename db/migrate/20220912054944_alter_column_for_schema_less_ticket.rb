# frozen_string_literal: true
class AlterColumnForSchemaLessTicket < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_qry = "ALTER TABLE helpdesk_schema_less_tickets MODIFY text_tc01 MEDIUMTEXT"
    MigrationTemplates.execute!("alter_table", sql: alter_qry)
  end
  
  def self.down
    alter_qry = "ALTER TABLE helpdesk_schema_less_tickets MODIFY text_tc01 TEXT"
    MigrationTemplates.execute!("alter_table", sql: alter_qry)
  end
end
