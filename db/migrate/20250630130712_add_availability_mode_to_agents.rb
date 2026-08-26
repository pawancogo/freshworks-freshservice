class AddAvailabilityModeToAgents < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      sql_add_column = 'ALTER TABLE agents ADD COLUMN availability_mode INTEGER NOT NULL DEFAULT 2;'
    MigrationTemplates.execute!('alter_table', sql: sql_add_column)
    rescue => e
      Rails.logger.error "Exception in adding column to agents: #{e.message}"
    end
  end

  def self.down
    begin
      sql_remove_column = 'ALTER TABLE agents DROP COLUMN availability_mode;'
      MigrationTemplates.execute!('alter_table', sql: sql_remove_column)
    rescue => e
      Rails.logger.error "Exception in removing column to agents: #{e.message}"
    end
  end
end