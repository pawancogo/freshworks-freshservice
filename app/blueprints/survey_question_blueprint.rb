# frozen_string_literal: true

class SurveyQuestionBlueprint < ApplicationBlueprint
  view :question_view do
    fields :id, :position, :deleted, :question
  end

  view :private_show_view do
    include_view :question_view
    fields :question_type, :mandatory, :score, :emoticon
    association :survey_question_choices, name: :survey_question_choices, blueprint: SurveyQuestionChoiceBlueprint, view: :private_show_view
  end

  view :associated_skeleton do
    include_view :question_view
    fields :survey_id, :deleted
    field :question_type do |question|
      SurveyConstants::QUESTION_TYPE[question.question_type]
    end
  end
end
