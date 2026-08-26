class AddCreatedByToOffboardingRequests < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = 'ALTER TABLE offboarding_requests
                ADD COLUMN created_by BIGINT(20) DEFAULT NULL;'
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      puts "Exception Occurred While Adding Created_by Column In Offboarding_requests #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = 'ALTER TABLE offboarding_requests
                DROP COLUMN created_by;'
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      puts "Exception Occurred While Dropping Created_by Column In Offboarding_requests #{e.message}"
    end
  end
end
