class AddMobilePersistentTokenToUsers < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      alter_table_sql = 'ALTER TABLE users ADD COLUMN mobile_persistent_token varchar(255);'
      MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
    rescue => e
      Rails.logger.error "Exception in adding column to users: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = 'ALTER TABLE users DROP COLUMN mobile_persistent_token;'
      MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
    rescue => e
      Rails.logger.error "Exception in removing column to users: #{e.message}"
    end
  end
end