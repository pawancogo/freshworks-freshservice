# frozen_string_literal: true

class SurveyQuestionChoiceBlueprint < ApplicationBlueprint
  view :private_show_view do
    fields :option, :id, :position, :deleted, :emoticon, :rating
  end

  view :associated_skeleton do
    include_view :private_show_view
    fields :survey_question_id, :deleted
  end
end
