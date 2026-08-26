class AddIndexToSurveyQuestionChoices < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE survey_question_choices ADD INDEX idx_account_id_survey_question_id_position_rating(account_id,survey_question_id,rating,position);'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE survey_question_choices DROP INDEX idx_account_id_survey_question_id_position_rating;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
