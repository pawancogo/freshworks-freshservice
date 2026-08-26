# frozen_string_literal: true
class SurveyV4Validation < ApiValidation
  attr_accessor :name, :survey_trigger_event, :thanks_msg, :survey_questions, :condition_data, :position, :survey_link_text

  validates :name, required: { allow_nil: false, message: :name_mandatory }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }, unless: -> { validation_context.eql?(:update_state) || validation_context.eql?(:toggle_agent_survey)}
  validates :survey_trigger_event, required: true, custom_inclusion: { in: SurveyConstants::SURVEY_SEND_WHILE.keys}, if: -> { validation_context.eql?(:update) }
  validate :validate_survey_questions, if: -> { validation_context.eql?(:update) }
  validate :can_activate_deactivate?, if: -> { validation_context.eql?(:update_state) }
  validate :validate_toggle_agent, if: -> { validation_context.eql?(:toggle_agent_survey) }

  def can_activate_deactivate?
    return if Workspace.current.try(:display_id) == @workspace_id.to_i
    errors.add(:surveys, :survey_activate_deactivate_error, name: 'state cannot be modified', code: 'operation_not_allowed')
  end

  def validate_toggle_agent
    return if User.current.ws_global_access?(:manage_customer_satisfaction_surveys)
    errors.add(:surveys, :survey_toggle_agent_error, name: 'Cannot enable/disable agent survey.', code: 'operation_not_allowed')
  end

  # rubocop:disable Metrics/AbcSize
  def validate_survey_questions
    return unless @survey_questions.present?
    questions = @survey_questions.select { |q| !q['deleted'] }
    if questions.length > SurveyConstants::QUESTION_MAX_COUNT_V4
      errors.add(:surveys, :survey_questions_length, length: SurveyConstants::QUESTION_MAX_COUNT_V4)
    end
    questions.each_with_index do |question, index|
      if(question['survey_question_choices'])
        choices = question['survey_question_choices'].select { |q| !q['deleted'] }
        unless choices.length.in?(SurveyConstants::CHOICE_MIN_COUNT..SurveyConstants::CHOICE_MAX_COUNT)
          errors.add(:surveys, :survey_choices_length, min: SurveyConstants::CHOICE_MIN_COUNT, max: SurveyConstants::CHOICE_MAX_COUNT)
        end
      end

      next if question['question_type'] == SurveyConstants::QUESTION_TYPE_BY_VALUE['rating_star']
      question_validator = SurveyQuestionValidation.new(question)
      next if question_validator.valid?
      question_validator.errors.messages.each do |attribute, error|
        next if error.empty?
        error_options["survey_question_#{index}_#{attribute.to_s}".to_sym] = question_validator.error_options[attribute.to_sym]
        errors.add("survey_question_#{index}_#{attribute.to_s}", error[0].to_s)
      end
    end
  end
end
