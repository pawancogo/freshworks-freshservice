# frozen_string_literal: true
class AddDeletedToHelpdeskTags < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE helpdesk_tags ADD COLUMN deleted boolean DEFAULT false;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      Rails.logger.error "Exception in adding column to helpdesk_tags: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE helpdesk_tags DROP COLUMN deleted;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      Rails.logger.error "Exception in adding column to helpdesk_tags: #{e.message}"
    end
  end
end
