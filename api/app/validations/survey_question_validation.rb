# frozen_string_literal: true

class SurveyQuestionValidation < ApiValidation
  attr_accessor :question, :question_type, :position, :deleted, :survey_question_choices

  validates :question, required: { allow_nil: false, message: :blank_question }, custom_length: { maximum: SurveyConstants::QUESTION_LENGTH }
  validates :question_type, required: true, custom_inclusion: { in: SurveyConstants::QUESTION_TYPE.keys}
  validates :position, allow_blank: true, numericality: { only_integer: true }
  validate :validate_question_choices

  def initialize(request_params, item = nil, allow_string_param = true)
    super(request_params, item, allow_string_param)
  end

  def validate_question_choices
    return if @survey_question_choices.nil?
    @survey_question_choices.each_with_index do |choice, index|
      if choice['option'].nil?
        errors.add("choice_option_#{index}", 'blank_choice')
       elsif choice['option'].length > SurveyConstants::CHOICE_LENGTH
         errors.add("choice_option_#{index}", 'choice_length', max: SurveyConstants::CHOICE_LENGTH)
      end
    end
  end
end
