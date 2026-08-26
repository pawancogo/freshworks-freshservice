class AddWorkspaceToSurveyResults < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE survey_results ADD workspace_id int(11), ADD INDEX `index_survey_results_on_accid_wsid_surveyid` (`account_id`, `workspace_id`, `survey_id`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    alter_table_sql = "ALTER TABLE surveys ADD INDEX `index_surveys_on_accid_wsid_name` (`account_id`, `workspace_id`, `name`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE survey_results drop workspace_id, DROP INDEX `index_survey_results_on_accid_wsid_surveyid`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    alter_table_sql = "ALTER TABLE surveys DROP INDEX `index_surveys_on_accid_wsid_name`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
