class PartitionTicketArchivedData < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      alter_table_sql = 'ALTER TABLE ticket_archived_data PARTITION BY HASH(account_id) PARTITIONS 128;'
      MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
    rescue => e
      Rails.logger.error "Exception in partitioning ticket_archived_data: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE ticket_archived_data REMOVE PARTITIONING;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      Rails.logger.error "Exception in removing partitions in ticket_archived_data: #{e.message}"
    end
  end
end