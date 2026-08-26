# frozen_string_literal: true

class RemoveNotNullConstraintInChatbotSettings < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard_name|
      begin
        alter_table_sql = 'ALTER TABLE chatbot_settings MODIFY portal_id bigint(20) NULL, MODIFY bot_name varchar(255) COLLATE utf8_unicode_ci NULL, MODIFY greeting_msg varchar(255) COLLATE utf8_unicode_ci NULL;'
        MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
      rescue => e
        puts "failed in #{shard_name} #{e.message}"
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard_name|
      begin
        alter_table_sql = 'ALTER TABLE chatbot_settings MODIFY portal_id bigint(20) NOT NULL, MODIFY bot_name varchar(255) COLLATE utf8_unicode_ci NOT NULL, MODIFY greeting_msg varchar(255) COLLATE utf8_unicode_ci NOT NULL;'
        MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
      rescue => e
        puts "failed in #{shard_name} #{e.message}"
      end
    end
  end
end
