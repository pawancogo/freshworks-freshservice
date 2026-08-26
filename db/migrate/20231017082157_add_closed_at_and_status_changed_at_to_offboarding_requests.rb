# frozen_string_literal: true
class AddClosedAtAndStatusChangedAtToOffboardingRequests < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      # Default is NULL until every subscription is moved to UBX
      query = 'ALTER TABLE offboarding_requests
                ADD COLUMN closed_at DATETIME default NULL,
                ADD COLUMN status_changed_at DATETIME default NULL;'
      MigrationTemplates.execute!('alter_table', sql: query)
    rescue => e
      puts "Exception Occurred #{e.message}"
    end
  end

  def self.down
    begin
      query = 'ALTER TABLE offboarding_requests DROP COLUMN closed_at, status_changed_at;'
      MigrationTemplates.execute!('alter_table', sql: query)
    rescue => e
      puts "Exception Occurred #{e.message}"
    end
  end
end
