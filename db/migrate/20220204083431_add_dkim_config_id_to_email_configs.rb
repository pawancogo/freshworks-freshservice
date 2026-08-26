# frozen_string_literal: true
class AddDkimConfigIdToEmailConfigs < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_query = 'ALTER TABLE email_configs ADD COLUMN dkim_config_id bigint;'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end

  def self.down
    begin
      alter_query = 'ALTER TABLE email_configs DROP COLUMN dkim_config_id;'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end
end
