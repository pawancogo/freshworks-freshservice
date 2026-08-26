class AlterSubflowDef < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    begin
      sql_add_column = "ALTER TABLE subflow_defs
                        ADD COLUMN loop_data text DEFAULT NULL;"
      MigrationTemplates.execute!('alter_table', sql: sql_add_column)
    rescue => e
      Rails.logger.error "Exception in adding column to subflow_defs: #{e.message}"
    end
  end

  def self.down
    begin
      sql_remove_column = "ALTER TABLE subflow_defs
                          DROP COLUMN loop_data;"
      MigrationTemplates.execute!('alter_table', sql: sql_remove_column)
    rescue => e
      Rails.logger.error "Exception in removing column to subflow_defs: #{e.message}"
    end
  end
end
