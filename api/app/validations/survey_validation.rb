# frozen_string_literal: true
class SurveyValidation < ApiValidation
	
  	attr_accessor :name, :survey_trigger_event, :order_of_options, :question, :thank_you_message, :options, :survey_questions, :surveys

	validates :name, required: { allow_nil: false, message: :name_mandatory }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
	validates :survey_trigger_event, required: true, custom_inclusion: { in: SurveyConstants::SURVEY_SEND_WHILE.keys}  
	validates :order_of_options, required: true, custom_inclusion: {in: SurveyConstants::SURVEY_ORDERS.keys}
	validates :question, :thank_you_message, required: true, data_type: { rules: String }
	validates :options,  required: true,  data_type: {rules: Hash}
	validate :validate_survey_questions
	validate :config_options

	def config_options
			if !@options.size.in?(2..5)
				errors.add(:surveys, :invalid_survey)
			else
				@options.each { |val|
					if @options["option_#{val[0][-1,1]}"].present?
						result = @options["option_#{val[0][-1,1]}"].keys - ["text", "follow_up_question"]
						if result.size > 0
							errors.add(:surveys, :invalid_config_keys, key: result[0])
						elsif  val[0].partition("_").last.to_i > @options.size
							errors.add(:surveys, :invalid_count, iv_option: val[0], valid_option: "option_#{@options.size}")
						end
						errors.add(:surveys, :blank_text) and return unless @options["option_#{val[0][-1,1]}"][:text].present?
					else
						errors.add(:surveys, :invalid_option, iv_option: val[0], valid_option: "option_#{val[0][-1,1]}")
					end
				}
			end
		end

		def validate_survey_questions
			return unless @survey_questions.present?
			questions = @survey_questions.select { |q| !q["deleted"] }
			if questions.length > SurveyConstants::QUESTION_MAX_COUNT
				errors.add(:surveys, :survey_questions_length, length: SurveyConstants::QUESTION_MAX_COUNT)
			end
			questions.each_with_index do |question, index|
				choices = question["survey_question_choices"].select { |q| !q["deleted"] }
				unless choices.length.in?(SurveyConstants::CHOICE_MIN_COUNT..SurveyConstants::CHOICE_MAX_COUNT)
					errors.add(:surveys, :survey_choices_length, min: SurveyConstants::CHOICE_MIN_COUNT, max: SurveyConstants::CHOICE_MAX_COUNT)
				end
				question_validator = SurveyQuestionValidation.new(question)
				next if question_validator.valid?
				question_validator.errors.each do |error|
					errors.add(error.attribute, error.type, **error.options)
				end
			end
		end
end
