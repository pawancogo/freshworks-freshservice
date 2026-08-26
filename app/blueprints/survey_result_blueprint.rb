class SurveyResultBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :survey_id, :remark_note_id, :workspace_id
    field :rating_for_central, name: :rating
    field :question_response_for_central, name: :question_data
    field :response_score_data, name: :result_score
    field :ss_response_id do |survey_result|
      survey_result.ss_response_id
    end
    field :ss_survey_display_id do |survey_result|
      survey_result.ss_survey_display_id
    end
    field :product_meta do |survey_result|
      survey_result.product_meta
    end
    field :ss_answer_present do |survey_result|
      survey_result.ss_answer_present
    end
  end

  view :ticket_survey_score do
    field :id
    field :survey_score, name: :score
  end

  view :note_show do
    include_view :ticket_survey_score# will be changed once Kanban adopts CSAT v4
    field :feedback_text
    field :rating do |f|
      SurveyHelper.render_survey_code(f.survey.options_count)[f.rating]
    end
  end

  view :survey_recently_rated_user do
    fields :id, :created_at, :updated_at
    association :customer, blueprint: UserBlueprint, view: :summary_with_suffix_name
  end

  view :central_associations do
    association :surveyable, blueprint: ::Ticket::TicketBlueprint, view: :polymorphic_associated_skeleton
    association :agent, blueprint: UserBlueprint, view: :associated_skeleton
    association :customer, blueprint: UserBlueprint, view: :associated_skeleton
    association :group, blueprint: GroupBlueprint, view: :associated_skeleton
  end

  view :questionnaire_data do
    field :feedback_text, name: :text, if: -> (_name, obj, _opt) { obj.old_survey_version? }
    field :feedback_qn, if: -> (_name, obj, _opt) { obj.old_survey_version? }  do |f|
      f.survey.config[:options].detect { |response| response[:code] == f.rating }[:question] if f.rating && f.survey.config[:options]
    end
    field :feedback, if: -> (_name, obj, _opt) { obj.old_survey_version? } do |f|
      f.remark_note&.note_lite_body&.body
    end
    field :question_data do |f|
      result_data = f.response_data
      if result_data.present?
        f.survey.all_questions.includes(:all_choices).where(id: result_data.keys, 'survey_question_choices.id': result_data.values).pluck(:question, 'survey_question_choices.option').map { |question, answer| { question: question, answer: answer } }
      end
    end
  end

  # used in support_v2
  view :support_show do
    include_view :questionnaire_data
    field :rating, name: :code
    field :responded_on do |f|
      I18n.t('js_translations.csat_response.response_time', date: format_date(f.updated_at)) if f.updated_at
    end
    field(:question) { |result, _options| result.survey.question }
    field(:thanks_message) { |result, _options| result.survey.thanks_msg }
    field :feedback_qn do |f|
      f.survey.config[:options].detect { |response| response[:code] == f.rating }[:question] if f.rating && f.survey.config[:options]
    end
    field :feedback do |f|
      f.remark_note&.note_lite_body&.body
    end
    field :response_data
    field :question_data do |f|
      result_data = f.response_data
      if result_data.present?
        f.survey.all_questions.includes(:all_choices).where(id: result_data.keys, 'survey_question_choices.id': result_data.values).pluck(:question, 'survey_question_choices.option').map { |question, answer| { question: question, answer: answer } }
      end
    end
  end

  def self.format_date(date)
    time_zone = User.current ? User.current.time_zone : (Account.current ? Account.current.time_zone : Time.zone)
    date.in_time_zone(time_zone).strftime(Account.current.date_type(:short_day_with_month_and_time))
  end

  view :response_data do
    include_view :questionnaire_data
    field :feedback_text, if: -> (_name, obj, _opt) { obj.old_survey_version? }
    field :updated_at
    field :rating, if: -> (_name, obj, _opt) { obj.old_survey_version? } do |f|
      SurveyHelper.render_survey_code(f.survey.options_count)[f.rating]
    end
    field :survey_score, name: :score, if: -> (_name, obj, _opt) { obj.new_survey_version? }
    field :response_data
    association :survey, name: :survey,  blueprint: SurveyBlueprint,  view: :private_v4_show_support_view
  end

  view :public_api_survey do
    fields :id, :created_at
    field :feedback_text, name: :overall_rating_text
    field :rating, name: :overall_rating
    field :primary_question do |f|
      f.survey.config[:options].detect { |response| response[:code] == f.rating }[:question]
    end
    field :questionnaire_responses do |f|
      result_data = f.response_data
      if result_data.present?
        f.survey.all_questions.includes(:all_choices).where(id: result_data.keys, 'survey_question_choices.id': result_data.values).pluck(:question, 'survey_question_choices.option').map { |question, answer| { question: { question_text: question } , answers: [ answer_text: answer ] } }
      end
    end
  end

  view :public_api_survey_v4 do
    fields :id, :created_at
    field :feedback_text, name: :overall_rating_text
    field :rating, name: :overall_rating
    field :primary_question do |f|
      if f.old_survey_version?
        followup_map = f.survey.config[:followup_map]
        if followup_map.present?
          fq_id = followup_map[f.rating]
          f.survey.survey_questions&.find_by(id: fq_id)[:question] if fq_id
        end
      end
    end
    field :survey_score, name: :score
    transform SurveyResultQuestionTransformer
  end
end
