# frozen_string_literal: true
class RemoveGoogleXmlFromGoogleContacts < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    begin
      alter_query = 'ALTER TABLE google_contacts DROP COLUMN google_xml;'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end

  def self.down
    begin
      alter_query = 'ALTER TABLE google_contacts ADD COLUMN google_xml text'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end
end
