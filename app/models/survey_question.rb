# frozen_string_literal: true

class SurveyQuestion < ApplicationRecord
  include SurveyConstants

  self.primary_key = :id
  self.table_name = 'survey_questions'
  belongs_to_account
  belongs_to :survey, class_name: 'Survey', foreign_key: :survey_id
  has_many :survey_question_choices, -> { where(deleted: false).order(:position).order(:rating) }, class_name: 'SurveyQuestionChoice', dependent: :destroy, inverse_of: :survey_question
  has_many :all_choices, -> { where(deleted: false).order(:position) }, class_name: 'SurveyQuestionChoice'
  accepts_nested_attributes_for :survey_question_choices
  before_update :delete_choices, if: [:deleted?]

  include ::UtilityConcerns::CentralService
  central_publishable central_target: :survey_question, blueprint: SurveyQuestionBlueprint

  xss_sanitize only: [:question]

  def delete_choices
    survey_question_choices.each do |ch|
      ch.deleted = true
    end
  end

  [:mandatory, :score, :emoticon].each do |type|
    define_method "#{type}" do
      !(question_properties.to_i & 2**QUESTION_PROP[type]).zero?
    end
  end

  def max_score
    all_choices.maximum(:rating)
  end
end
