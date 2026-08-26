# frozen_string_literal: true

class SurveyQuestionChoice < ApplicationRecord
  self.primary_key = :id
  self.table_name = 'survey_question_choices'
  include ::UtilityConcerns::CentralService
  central_publishable central_target: :survey_question_choices, blueprint: SurveyQuestionChoiceBlueprint
  belongs_to_account
  belongs_to :survey_question, class_name: 'SurveyQuestion', foreign_key: :survey_question_id
  xss_sanitize  only: [:option]
end
