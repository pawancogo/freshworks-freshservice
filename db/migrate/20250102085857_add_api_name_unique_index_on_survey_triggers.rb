class AddApiNameUniqueIndexOnSurveyTriggers < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_index_sql = 'ALTER TABLE `survey_triggers` ADD UNIQUE INDEX index_survey_triggers_on_accid_ws_name (`account_id`, `workspace_id`, `name`),
    ADD INDEX index_survey_triggers_on_accid_ws_apiname (`account_id`, `workspace_id`, `api_name`),
    DROP INDEX index_survey_triggers_on_account_id_and_name;'
    MigrationTemplates.execute!('alter_table', sql: alter_index_sql)
  end

  def self.down
    alter_index_sql = 'ALTER TABLE `survey_triggers` ADD UNIQUE INDEX index_survey_triggers_on_account_id_and_name (`account_id`, `name`),
    DROP INDEX index_survey_triggers_on_accid_ws_name, DROP INDEX index_survey_triggers_on_accid_ws_apiname;'
    MigrationTemplates.execute!('alter_table', sql: alter_index_sql)
  end
end
