# frozen_string_literal: true
class AddEtagToGoogleContacts < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    begin
      alter_query = 'ALTER TABLE google_contacts ADD COLUMN etag varchar(100) DEFAULT NULL'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end

  def self.down
    begin
      alter_query = 'ALTER TABLE google_contacts DROP COLUMN etag;'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end
end
