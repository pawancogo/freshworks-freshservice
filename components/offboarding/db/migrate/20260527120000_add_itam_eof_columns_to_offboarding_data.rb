# frozen_string_literal: true

class AddItamEofColumnsToOffboardingData < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql = 'ALTER TABLE offboarding_data ' \
          'ADD COLUMN itam_asset_data json NULL, ' \
          'ADD COLUMN itam_software_data json NULL, ' \
          'ADD COLUMN itam_device_data json NULL, ' \
          'ADD COLUMN itam_resource_data json NULL, ' \
          'ADD COLUMN itam_business_service_data json NULL'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE offboarding_data ' \
          'DROP COLUMN itam_asset_data, ' \
          'DROP COLUMN itam_software_data, ' \
          'DROP COLUMN itam_device_data, ' \
          'DROP COLUMN itam_resource_data, ' \
          'DROP COLUMN itam_business_service_data'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
