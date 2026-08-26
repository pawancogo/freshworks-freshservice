# frozen_string_literal: true
class AddParentContextTypeToFeedbacks < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      sql_add_column = 'ALTER TABLE feedbacks ADD COLUMN parent_context_type INTEGER NOT NULL DEFAULT 0;'
      MigrationTemplates.execute!('alter_table', sql: sql_add_column)
    rescue => e
      Rails.logger.error "Exception in adding column to feedbacks: #{e.message}"
    end
  end

  def self.down
    begin
      sql_remove_column = 'ALTER TABLE feedbacks DROP COLUMN parent_context_type;'
      MigrationTemplates.execute!('alter_table', sql: sql_remove_column)
    rescue => e
      Rails.logger.error "Exception in removing column from feedbacks: #{e.message}"
    end
  end
end
