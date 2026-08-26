# frozen_string_literal: true
class AddSyncTokenToGoogleAccounts < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    begin
      alter_query = 'ALTER TABLE google_accounts ADD COLUMN sync_token varchar(255) DEFAULT NULL'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end

  def self.down
    begin
      alter_query = 'ALTER TABLE google_accounts DROP COLUMN sync_token;'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end
end
