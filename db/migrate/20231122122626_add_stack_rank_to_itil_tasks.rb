# frozen_string_literal: true
class AddStackRankToItilTasks < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = 'ALTER TABLE itil_tasks ADD COLUMN stack_rank SMALLINT UNSIGNED DEFAULT NULL'
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.error "Exception in adding column to itil_tasks: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = 'ALTER TABLE itil_tasks DROP COLUMN stack_rank'
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.error "Exception in dropping column to itil_tasks: #{e.message}"
    end
  end
end
