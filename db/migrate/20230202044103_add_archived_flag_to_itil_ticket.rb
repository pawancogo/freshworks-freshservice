class AddArchivedFlagToItilTicket < ActiveRecord::Migration[5.2]

  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE itil_tickets ADD COLUMN archived TINYINT(1) DEFAULT FALSE;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      Rails.logger.info "Exception in adding archived flag to itil_tickets: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE itil_tickets DROP COLUMN archived;"
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.info "Exception in removing archived flag to itil_tickets: #{e.message}"
    end
  end
end
