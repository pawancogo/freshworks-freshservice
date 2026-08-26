class AddTemplateIdToOnboardingData < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = 'ALTER TABLE onboarding_data
                ADD COLUMN template_id BIGINT(20) DEFAULT NULL,
                ADD COLUMN onboarding_request_id BIGINT(20) DEFAULT NULL;'
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      puts "Exception Occurred While Adding template_id Column In onboarding_data #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = 'ALTER TABLE onboarding_data
                DROP COLUMN template_id,
                DROP COLUMN onboarding_request_id;'
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      puts "Exception Occurred While Dropping template_id Column In onboarding_data #{e.message}"
    end
  end
end
