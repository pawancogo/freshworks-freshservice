class AddCreatedUpdatedAtInTicketTextFieldData < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_query = 'ALTER TABLE helpdesk_ticket_text_field_data
                  add column `created_at` DATETIME, add column `updated_at` DATETIME;'
    MigrationTemplates.execute!('alter_table', sql: alter_query)
  end

  def self.down
    alter_query = 'ALTER TABLE helpdesk_ticket_text_field_data drop column `created_at`, drop column `updated_at` ;'
    MigrationTemplates.execute!('alter_table', sql: alter_query)
  end
end
