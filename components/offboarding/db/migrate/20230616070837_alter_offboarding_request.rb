# frozen_string_literal: true
class AlterOffboardingRequest < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql = 'ALTER TABLE offboarding_requests MODIFY COLUMN ticket_id bigint NULL'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE offboarding_requests ALTER COLUMN ticket_id SET NOT NULL'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
