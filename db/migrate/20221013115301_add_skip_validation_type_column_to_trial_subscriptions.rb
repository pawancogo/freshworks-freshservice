class AddSkipValidationTypeColumnToTrialSubscriptions < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE trial_subscriptions ADD COLUMN skip_validation_type tinyint(4) UNSIGNED DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE trial_subscriptions DROP COLUMN skip_validation_type;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
