def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

def self.account
  Account.current
end

template_type = Current.workspace_creation_seeding[:template_type]

def self.seed_hr_survey_ws_data
end

def self.seed_csat_v4
  default_v4_survey = seed_csat_v4_survey
  default_choice_qn = seed_csat_v4_question(default_v4_survey.id, {
    question: 'Please tell us what you think of your support experience.',
    question_type: 1,
    position: 1,
    question_properties: 6
  })
  seed_csat_v4_question_choice(default_choice_qn.id, {
    option: 'Very Good',
    rating: 4,
    position: 1,
    emoticon: 101
  })
  seed_csat_v4_question_choice(default_choice_qn.id, {
    option: 'Good',
    rating: 3,
    position: 2,
    emoticon: 102
  })
  seed_csat_v4_question_choice(default_choice_qn.id, {
    option: 'Neutral',
    rating: 2,
    position: 3,
    emoticon: 201
  })
  seed_csat_v4_question_choice(default_choice_qn.id, {
    option: 'Bad',
    rating: 1,
    position: 4,
    emoticon: 301
  })
  seed_csat_v4_question_choice(default_choice_qn.id, {
    option: 'Very Bad',
    rating: 0,
    position: 5,
    emoticon: 302
  })

  seed_csat_v4_question(default_v4_survey.id, {
    question: 'Thank you for your feedback! Let us know how we can improve your experience.',
    question_type: 3,
    position: 2,
    question_properties: 0
  })
end

def self.seed_csat_v4_survey
  default_v4_survey = Survey.seed(:account_id, :workspace_id, :name) do |survey|
    survey.account_id = account.id
    survey.name = "Default Survey (#{Workspace.current.name})"
    survey.active = true
    survey.user_id = account.system_user_from_cache.id
    survey.send_while = Survey::CLOSED_NOTIFICATION
    survey.config = {
      condition_data: {},
      rule_data: nil,
      csat_link_text: 'Take the survey',
      thanks_msg: 'Thank you! We have successfully submitted your feedback!',
      thanks_img: nil,
      regulate: {
        count: nil,
        expiry: nil
      }
    }
    survey.workspace_id = workspace_id
  end
  default_v4_survey.reload
  default_v4_survey
end

def self.seed_csat_v4_question(survey_id, question_params = {})
  survey_question = SurveyQuestion.seed(:account_id, :survey_id, :question) do |survey_question|
    survey_question.account_id = account.id
    survey_question.survey_id = survey_id
    survey_question.question = question_params[:question]
    survey_question.question_type = question_params[:question_type]
    survey_question.position = question_params[:position]
    survey_question.question_properties = question_params[:question_properties]
    survey_question.deleted = false
  end
  survey_question.reload
  survey_question
end

def self.seed_csat_v4_question_choice(survey_question_id, choice_params = {})
  survey_qn_choice = SurveyQuestionChoice.seed(:account_id, :survey_question_id, :option ) do |survey_question_choice|
    survey_question_choice.account_id = account.id
    survey_question_choice.survey_question_id = survey_question_id
    survey_question_choice.option = choice_params[:option]
    survey_question_choice.rating = choice_params[:rating]
    survey_question_choice.position = choice_params[:position]
    survey_question_choice.emoticon = choice_params[:emoticon]
    survey_question_choice.deleted = false
  end
  survey_qn_choice.reload
  survey_qn_choice
end

def self.seed_it_survey_ws_data
  begin
    if account.csat_survey_serv?
      SidekiqWorker.enqueue(Csat::FixtureWorker, { workspace_id: workspace_id }) if !Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.eql?(workspace_id) && !Workspace.current.cloned_workspace?
    else
      seed_csat_v4
    end
  rescue => e
    Rails.logger.info("rescue in survey data seeding Exception: #{e&.class} Exception Message: #{e&.message}- backtrace- #{e&.backtrace}")
  end
end

def self.seed_facilities_survey_ws_data
end

def self.seed_legal_survey_ws_data
end

def self.seed_finance_survey_ws_data
end

def self.seed_all_purpose_survey_ws_data
end

begin
  self.send("seed_#{template_type}_survey_ws_data")
rescue => e
  Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("Error while creating survey, acc: #{Account.current.id}") }
end
