class AddCreatedByToOnboardingRequests < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = 'ALTER TABLE onboarding_requests
                ADD COLUMN created_by BIGINT(20) DEFAULT NULL;'
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      puts "Exception Occurred While Adding Created_by Column In Onboarding_requests #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = 'ALTER TABLE onboarding_requests
                DROP COLUMN created_by;'
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      puts "Exception Occurred While Dropping Created_by Column In Onboarding_requests #{e.message}"
    end
  end
end
