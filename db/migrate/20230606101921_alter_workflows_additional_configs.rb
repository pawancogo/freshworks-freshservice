class AlterWorkflowsAdditionalConfigs < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql_query = "ALTER TABLE workflows MODIFY COLUMN additional_config MEDIUMTEXT;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql_query)
    rescue => e
      Rails.logger.info "Exception in alter workflows table additional config column: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql_querry = "ALTER TABLE workflows MODIFY COLUMN additional_config TEXT;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql_querry)
    rescue => e
      Rails.logger.info "Exception in alter workflows table additional config column: #{e.message}"
    end
  end
end
