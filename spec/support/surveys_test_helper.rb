# ['ticket_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module SurveysTestHelper
  # include TicketHelper

  # def survey_pattern(_expected_output = {}, survey)
  #   feedback = survey.survey_remark.feedback.body if survey.survey_remark
  #   {
  #     id: survey.id,
  #     survey_id: survey.survey_id,
  #     user_id: survey.customer_id,
  #     agent_id: survey.agent_id,
  #     group_id: survey.group_id,
  #     ticket_id: survey.surveyable.display_id,
  #     ratings: { default_questions: survey.rating },
  #     feedback: feedback,
  #     created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
  #     updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
  #   }
  # end

  def survey_pattern(expected_output = {}, survey)
    {
      id: expected_output[:id ] || survey.id,
      name: expected_output[:name] || survey.name,
      send_while: expected_output[:send_while] || SurveyConstants::SURVEY_SEND_WHILE.key(survey.send_while),
      order_of_options: expected_output[:order_of_options] || SurveyConstants::SURVEY_ORDERS.key(survey.config.dig(:order)),
      question: expected_output[:question] || survey.config.dig(:question),
      options: expected_output[:options] || create_options(survey),
      thanks_msg: expected_output[:thanks_msg] || survey.config.dig(:thanks_msg),
      created_time: expected_output[:created_time] || survey.created_at.utc.as_json,
      updated_time: expected_output[:updated_time] || survey.updated_at.utc.as_json,
      user_id: expected_output[:user_id] || survey.user_id,
      active: expected_output[:active] || survey.active
    }
  end

  def create_options(survey)
    options = {}
    i = 0
    survey.config.dig(:options).each { |a| 
            a.delete(:code)
            a[:follow_up_question] = a.delete(:question)
            options["option_"+(i+=1).to_s] =  a
     }
     options
  end

  def config_data
    {
      question: Faker::Lorem.paragraph,
      order: 0,
      options: [
        {
          code: 101,
          text: Faker::Name.name,
          question:  Faker::Lorem.paragraph
        },
        {
          code: 102,
          text: Faker::Name.name,
          question:  Faker::Lorem.paragraph
        }],
        thanks_msg: Faker::Lorem.paragraph
    }
  end

  def create_survey 
    survey = @account.surveys.build(name: Faker::Name.name, send_while: 1, config: {})  
    survey.active = false 
    survey.user_id = User.first.id  
    survey.link_text = survey.happy_text = survey.unhappy_text = survey.neutral_text = "NULL" 
    survey.config = config_data 
    survey.save 
    survey.workspace_id = Workspace.primary_workspace_display_id
    survey  
  end

  def create_v4_survey(params = {})
    survey = @account.surveys.build(name: Faker::Name.name, send_while: params[:send_while] || 1, config: {condition_data: params[:condition_data] || {"all" => [{"name" => "department_id", "operator" => "is", "value" => @account.departments.first&.id&.to_s, "evaluate_on" => "ticket"}]}})
    survey.active = true
    survey.position = 1
    survey.workspace_id = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    survey.save
    choices = survey_question_params_v4.delete(:survey_question_choices)
    q = survey.survey_questions.build(survey_question_params_v4.except(:mandatory, :emoticon, :score, :survey_question_choices))
    q.save
    choices.each do |ch|
      choice = q.survey_question_choices.build(ch)
      choice.save
    end
    q1 = survey.survey_questions.build(survey_question_params_v4({position: 2}).except(:mandatory, :emoticon, :score, :survey_question_choices))
    q1.save
    choices.each do |ch|
      choice = q1.survey_question_choices.build(ch)
      choice.save
    end
    q2 = survey.survey_questions.build(survey_question_params_v4({position: 3, type: 3}).except(:mandatory, :emoticon, :score, :survey_question_choices))
    q2.save
    survey
  end

  def create_raw_v4_survey
    survey = @account.surveys.build(name: Faker::Name.name, send_while: 1, config: {condition_data: {"all"=>[{"name"=>"department_id", "operator"=>"is", "value"=>@account.departments.first&.id&.to_s, "evaluate_on"=>"ticket"}]}})
    survey.active = false
    survey.position = 1
    survey.save
    survey
  end

  def create_v4_survey_widget(options = {})
    survey = @account.surveys.build(name: Faker::Name.name, send_while: 1, config: {condition_data: {"all"=>[{"name"=>"department_id", "operator"=>"is", "value"=>@account.departments.first&.id&.to_s, "evaluate_on"=>"ticket"}]}})
    survey.active = false
    survey.workspace_id = options[:workspace_id] || nil
    survey.position = 1
    survey.save
    choices = survey_question_params_v4.delete(:survey_question_choices)
    q = survey.survey_questions.build(survey_question_params_v4_widget.except(:mandatory, :emoticon, :score, :survey_question_choices))
    q.save
    choices.each do |ch|
      choice = q.survey_question_choices.build(ch)
      choice.save
    end
    q1 = survey.survey_questions.build(survey_question_params_v4.except(:mandatory, :emoticon, :score, :survey_question_choices))
    q1.save
    choices.each do |ch|
      choice = q1.survey_question_choices.build(ch)
      choice.save
    end
    survey
  end

  def create_v4_survey_rating_widget(options = {})
    survey = @account.surveys.build(name: Faker::Name.name, send_while: 1, config: {condition_data: {"all"=>[{"name"=>"department_id", "operator"=>"is", "value"=>@account.departments.first&.id&.to_s, "evaluate_on"=>"ticket"}]}})
    survey.active = false
    survey.workspace_id = options[:workspace_id] || nil
    survey.position = 1
    survey.save
    choices = survey_question_params_v4.delete(:survey_question_choices)
    q = survey.survey_questions.build(survey_question_params_v4_rating_widget.except(:mandatory, :emoticon, :score, :survey_question_choices))
    q.save
    choices.each do |ch|
      choice = q.survey_question_choices.build(ch)
      choice.save
    end
    q1 = survey.survey_questions.build(survey_question_params_v4.except(:mandatory, :emoticon, :score, :survey_question_choices))
    q1.save
    choices.each do |ch|
      choice = q1.survey_question_choices.build(ch)
      choice.save
    end
    survey
  end

  def create_survey_result(survey_id)
    survey_result = @account.survey_results.build(account_id: @account.id,survey_id: survey_id)
    survey_result.save
    survey_result
  end

  def create_survey_remark(survey_result_id)
    survey_remark = @account.survey_remarks.build(account_id: @account.id,survey_result_id: survey_result_id)
    survey_remark.save
    survey_remark
  end

  def survey_params_v4(survey)
    {
      name: survey.name,
      position: survey.position,
      csat_link_text: "take the survey",
      rule_data: [],
      condition_data: {"all"=>[{"name"=>"source", "operator"=>"is", "value"=>"1", "evaluate_on"=>"ticket"}]},
      thanks_msg: Faker::Name.name,
      thanks_img: 1,
      regulate_count: nil,
      regulate_expiry: nil,
      survey_trigger_event: "Ticket Closure",
      survey_questions: []
    }
  end

  def survey_params_v4_with_questions(survey)
    {
      name: survey.name,
      position: survey.position,
      csat_link_text: "take the survey",
      rule_data: [],
      condition_data: {"all"=>[{"name"=>"source", "operator"=>"is", "value"=>"1", "evaluate_on"=>"ticket"}]},
      thanks_msg: Faker::Name.name,
      thanks_img: 1,
      regulate_count: nil,
      regulate_expiry: nil,
      survey_trigger_event: "Ticket Closure",
      survey_questions: Array.new(2) { survey_question_params_v4 }
    }
  end

  def survey_params_v4_with_questions_widget(survey)
    {
      name: survey.name,
      position: survey.position,
      csat_link_text: "take the survey",
      rule_data: [],
      condition_data: {"all"=>[{"name"=>"source", "operator"=>"is", "value"=>"1", "evaluate_on"=>"ticket"}]},
      thanks_msg: Faker::Name.name,
      thanks_img: 1,
      regulate_count: nil,
      regulate_expiry: nil,
      survey_trigger_event: "Ticket Closure",
      survey_questions: Array.new(2) { survey_question_params_v4_widget }
    }
  end

  def survey_params_v4_with_rating_widget(survey)
    {
      name: survey.name,
      position: survey.position,
      csat_link_text: "take the survey",
      rule_data: [],
      condition_data: {"all"=>[{"name"=>"source", "operator"=>"is", "value"=>"1", "evaluate_on"=>"ticket"}]},
      thanks_msg: Faker::Name.name,
      thanks_img: 1,
      regulate_count: nil,
      regulate_expiry: nil,
      survey_trigger_event: "Ticket Closure",
      survey_questions: Array.new(2) { survey_question_params_v4_rating_widget }
    }
  end

  def survey_params_v4_with_questions_for_v4_clone(survey)
    params = {
      name: survey.name,
      position: survey.position,
      csat_link_text: "take the survey",
      rule_data: [{ 'condition'=>[{'name' => survey.survey_questions[0]&.id.to_s , 'operator'=>'is', 'value'=> survey.survey_questions[0]&.survey_question_choices[0]&.id.to_s}], 'action'=>[{'name'=>'hide', 'value'=> survey.survey_questions[1]&.id.to_s}]}],
      condition_data: {"all"=>[{"name"=>"source", "operator"=>"is", "value"=>"1", "evaluate_on"=>"ticket"}]},
      thanks_msg: Faker::Name.name,
      thanks_img: 1,
      regulate_count: nil,
      regulate_expiry: nil,
      survey_trigger_event: "Ticket Closure",
      survey_questions: Array.new(3) { survey_question_params_v4 }
    }
    params[:survey_questions].each_with_index do |e, index|
      e[:position] = survey.survey_questions[index].position
    end
    params
  end

  def survey_question_params_v4(params = {})
    { 
      question: Faker::Lorem.paragraph, 
      question_type: params[:type] || 1,
      deleted: false,
      position: params[:position] || 1,
      mandatory: false,
      emoticon: true,
      score: true,
      question_properties: 0,
      survey_question_choices: Array.new(2) { survey_question_choice_params_v4 }
    }
  end

  def survey_question_params_v4_widget
    {
      question: Faker::Lorem.paragraph,
      question_type: 1,
      deleted: false,
      position: 1,
      mandatory: false,
      emoticon: true,
      score: true,
      question_properties: 6,
      survey_question_choices: Array.new(2) { survey_question_choice_params_v4 }
    }
  end

  def survey_question_params_v4_rating_widget
    {
      question: Faker::Lorem.paragraph,
      question_type: 4,
      deleted: false,
      position: 1,
      mandatory: false,
      emoticon: true,
      score: true,
      question_properties: 6,
      survey_question_choices: Array.new(2) { survey_question_choice_params_v4 }
    }
  end

  def survey_question_choice_params_v4
    { 
      emoticon: "101",
      rating: rand(1..10),
      option: Faker::Name.name, 
      deleted: false 
    }
  end

  # def survey_custom_rating_pattern(expected_output = {}, survey)
  #   survey_result = survey_pattern(expected_output, survey)
  #   survey_result[:ratings] = survey.custom_ratings
  #   survey_result
  # end

  # def index_survey_pattern(surveys)
  #   pattern = []
  #   surveys.each do |survey|
  #     active_survey = active_classic_survey_rating(survey)
  #     if Account.current.new_survey_enabled?
  #       survey_questions = survey.survey_questions.map do |q|
  #         if q.default
  #           survey = { id: 'default_question', label: q.label, accepted_ratings: q.face_values, default: true }
  #         else
  #           survey = { id: "question_#{q.id}", label: q.label, accepted_ratings: q.face_values }
  #         end
  #         survey
  #       end
  #       active_survey.merge!(questions: survey_questions)
  #     end
  #     pattern << active_survey
  #   end
  #   pattern
  # end

  # def active_classic_survey_rating(survey)
  #   {
  #     id: survey.id,
  #     title: survey.title_text
  #   }
  # end

  # def create_survey(number, custom_survey = true)
  #   survey = @account.surveys.build(title_text: I18n.t('admin.surveys.new_layout.default_survey'),
  #                                   thanks_text: I18n.t('admin.surveys.new_thanks.thanks_feedback'),
  #                                   feedback_response_text: I18n.t('admin.surveys.new_thanks.feedback_response_text'),
  #                                   comments_text: I18n.t('admin.surveys.new_thanks.comments_feedback'),
  #                                   active: (@account.features?(:survey_links) ? true : false),
  #                                   can_comment: true,
  #                                   default: false)
  #   survey.save
  #   if custom_survey
  #     unhappy_text = survey.unhappy_text.blank? ? I18n.t('helpdesk.ticket_notifier.reply.unhappy') : survey.unhappy_text
  #     neutral_text = survey.neutral_text.blank? ? I18n.t('helpdesk.ticket_notifier.reply.neutral') : survey.neutral_text
  #     happy_text = survey.happy_text.blank? ? I18n.t('helpdesk.ticket_notifier.reply.happy') : survey.happy_text
  #     survey_question = CustomSurvey::SurveyQuestion.new(
  #       account_id: @account.id,
  #       name: 'default_survey_question',
  #       label: survey.link_text,
  #       position: 1,
  #       survey_id: survey.id,
  #       field_type: :custom_survey_radio,
  #       default: true,
  #       custom_field_choices_attributes: [
  #         { position: 1, _destroy: 0, value: unhappy_text, face_value: CustomSurvey::Survey::EXTREMELY_UNHAPPY },
  #         { position: 2, _destroy: 0, value: neutral_text, face_value: CustomSurvey::Survey::NEUTRAL },
  #         { position: 3, _destroy: 0, value: happy_text, face_value: CustomSurvey::Survey::EXTREMELY_HAPPY }
  #       ]
  #     )
  #     survey_question.column_name = "cf_int0#{number}"
  #     survey_question.save
  #   end
  # end

  # def create_survey_result(ticket, rating, response_note = nil)
  #   old_rating = CustomSurvey::Survey.old_rating rating.to_i
  #   result = @account.custom_survey_results.build(account_id: @account,
  #                                                 survey_id: @account.survey.id,
  #                                                 surveyable_id: ticket.id,
  #                                                 surveyable_type: 'Helpdesk::Ticket',
  #                                                 customer_id: ticket.requester_id,
  #                                                 agent_id: response_note ? response_note.user_id : ticket.responder_id,
  #                                                 group_id: ticket.group_id,
  #                                                 response_note_id: ticket,
  #                                                 custom_field: {
  #                                                   "#{@account.survey.default_question.name}" => rating
  #                                                 },
  #                                                 rating: old_rating)
  #   result.save
  #   result
  # end

  # def ticket
  #   ticket = Helpdesk::Ticket.last || create_ticket(ticket_params_hash)
  #   ticket
  # end

  # def v1_survey_params
  #   { rating: 1,  feedback: Faker::Lorem.paragraph }
  # end

  # def v2_survey_params
  #   { ratings: { default_question: 103 },  feedback: Faker::Lorem.paragraph }
  # end

  # def v2_classic_survey_params
  #   { ratings: { default_question: 1 },  feedback: Faker::Lorem.paragraph }
  # end

  # def v2_classic_survey_payload
  #   v2_classic_survey_params.to_json
  # end

  # def v2_survey_payload
  #   v2_survey_params.to_json
  # end

  # def v1_survey_payload
  #   v1_survey_params.to_json
  # end

  # def stub_custom_survey(flag)
  #   @account.class.any_instance.stubs(:new_survey_enabled?).returns(flag)
  # end

  # def unstub_custom_survey
  #   @account.class.any_instance.unstub(:new_survey_enabled?)
  # end

  # def deactivate_survey
  #   if @account.new_survey_enabled?
  #     survey = @account.survey
  #     survey.active = 0
  #     survey.save
  #   else
  #     delete_survey_link_feature
  #   end
  # end

  # def delete_survey_link_feature
  #   @account.features.delete @account.features.survey_links
  # end

  # def create_survey_link_feature
  #   @account.features.survey_links.create
  # end

  # def activate_survey
  #   if @account.new_survey_enabled?
  #     survey = @account.survey
  #     survey.active = 1
  #     survey.save
  #   else
  #     create_survey_link_feature
  #   end
  # end
end
