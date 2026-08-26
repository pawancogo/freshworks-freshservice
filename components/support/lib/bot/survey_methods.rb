module Bot::SurveyMethods

  def add_survey_feedback
    ActiveRecord::Base.transaction do
      survey_result_params = { survey_id: survey_info.try(:id), customer_id: @ticket.requester_id,
                               agent_id: @ticket.responder_id, group_id: @ticket.group_id, rating: rating_info }
      survey_result_params[:workspace_id] = @ticket.workspace_id
      @survey_result = @ticket.survey_results.create(survey_result_params)
      add_feedback(params[:feedback])
    end
  end

  private

  def survey_info
    @survey = Account.current.surveys.find_by(id: params[:survey_id])
  end

	def rating_info
			@survey = Account.current.surveys.find_by(id: params[:survey_id])
			if @survey&.migrated_survey?
				question = @survey.primary_question
				q_id = question.id
				choice_id = params[:questionnaire_data][q_id.to_s].to_s
				@rating = question.survey_question_choices.find_by(id: choice_id)&.emoticon
			else
				@rating = nil
			end
	end

	# rubocop:disable Metrics/PerceivedComplexity
	def add_feedback(feedback = "")
		return unless feedback.present? || params[:questionnaire_data].present?
		@survey_result.add_feedback(feedback) unless @survey_result.survey&.migrated_survey?
		data = params[:questionnaire_data]
		return unless data.present?
		transformed_data = {}
		data.each do |k, val|
			next unless val.present?
			if val.is_a?(Array)
				value = val.map(&:to_i)
			elsif /\A\d+\z/ === val
				value = val.to_i
			else
				value = val
			end
			transformed_data[k.to_i] = value
		end
		transformed_data = transformed_data.to_hash
		transformed_data.each do |key, val|
				transformed_data[key] = RailsFullSanitizer.sanitize(val) if val.is_a?(String)
		end
			@survey_result.extracted_rating = extract_rating(transformed_data)
			transformed_data = {question_data: transformed_data}
			transformed_data[:score_data] = @score if defined?(@score)
			if @survey_result.survey&.migrated_survey?
				if @survey_result.survey&.config[:followup_map].present?
					followup_qn_id = (data.reject { |_k, v| v.blank? }.keys & @survey.config[:followup_map].values.map(&:to_s)).first
					feedback = data[followup_qn_id] if followup_qn_id
				end
				@survey_result.add_feedback(feedback)
			end
		@survey_result.response_data = transformed_data
		@survey_result.save!
	end
	# rubocop:enable Metrics/PerceivedComplexity

	def extract_rating(data)
		questions = @survey_result.survey.all_questions.includes(:all_choices).where(id: data.keys)
		acquired_score = 0
		total_score = 0
		questions.each do |q|
			next unless q.score
			choice = q.all_choices.find_by(id: data[q.id])
			qn_max_score = q.max_score
			total_score += qn_max_score.to_i
			qn_acquired_score = choice.rating
			acquired_score += qn_acquired_score.to_i
		end
		return nil if total_score == 0
		@score = {acquired_score: acquired_score, total_score: total_score}
		percentage = (acquired_score.to_f / total_score) * 100
		rating = nil
		Survey::RESPONSE_RANGE.each do |k, v|
			rating = v if k.include?(percentage)
		end
		rating
	end
end
