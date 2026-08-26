module SurveysHelper
  def create_survey_handle(ticket, send_while, note=nil)
    s_handle = ticket.survey_handles.build({
      :id_token => Digest::MD5.hexdigest(Helpdesk::SECRET_1 + ticket.id.to_s +
        Time.now.to_f.to_s).downcase,
      :sent_while => send_while
    })
    s_handle.account_id = ticket.account_id
    s_handle.survey_id = ticket.account.survey.id
    s_handle.response_note_id = note.id if note
    s_handle.save

    s_handle
  end

  def create_dummy_survey(options = {})
    survey = @account.surveys.build
    survey.send_while = Survey::CLOSED_NOTIFICATION
    survey.user_id = options[:user_id] || @user.id
    survey.active = 1
    survey.config[:question] = "How did you like our service?"
    survey.config[:order] = 0
    survey.config[:options_count] = 3
    survey.config[:thank_you_msg] = "Thanks for your feedback!"
    survey.config[:options] = []
    survey.config[:options][0] = {}
    survey.config[:options][0][:code] = 101
    survey.config[:options][0][:text] = "GOOD"
    survey.config[:options][1] = {}
    survey.config[:options][1][:code] = 201
    survey.config[:options][1][:text] = "NEUTRAL"
    survey.config[:options][1][:question] = "How can we improve your experience?"
    survey.config[:options][2] = {}
    survey.config[:options][2][:code] = 301
    survey.config[:options][2][:text] = "BAD"
    survey.config[:options][2][:question] = "How can we improve your experience?"
    survey.link_text = "NULL"
    survey.save!
    survey
  end

  def create_v4_survey(options = {})
    survey = Account.current.surveys.build
    survey.send_while = Survey::CLOSED_NOTIFICATION
    survey.user_id = options[:user_id] || @user.id
    survey.active = 1
    survey.link_text = "NULL"
    survey.config = {}
    survey.config[:condition_data] = {}
    survey.config[:rule_data] = nil
    survey.config[:csat_link_text] = "Take the survey"
    survey.config[:thanks_msg] = ""
    survey.config[:thanks_img] = nil
    survey.config[:regulate] = { count: nil, expiry: nil }
    survey.save!
    survey
  end

  def create_migrated_survey(options = {})
    @survey = create_v4_survey(options)
    @primary_question = create_survey_question({survey_id: @survey.id})
    @survey_question_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @primary_question.id, position: 1, emoticon: 301, rating: 0})
    @survey_question_choice_second = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @primary_question.id, position: 2, emoticon: 201, rating: 1})
    @survey_question_choice_third = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @primary_question.id, position: 3, emoticon: 101, rating: 2})
    @followup_question1 = create_survey_question({survey_id: @survey.id, question_type: 3})
    @followup_question2 = create_survey_question({survey_id: @survey.id, question_type: 3})
    @survey.config[:primary_question_id] = @primary_question&.id
    @survey.config[:followup_map] = {}
    @survey.config[:followup_map][301] = @followup_question1&.id
    @survey.config[:followup_map][201] = @followup_question2&.id
    @survey.save!
    @survey
  end

  def create_survey_result(options = {})
    ticket_id = options[:ticket_id] || create_ticket.id
    survey_result = @account.survey_results.build
    survey_result[:survey_id] = options[:survey_id]
    survey_result[:surveyable_id] = ticket_id
    survey_result[:surveyable_type] = Helpdesk::Ticket
    survey_result[:customer_id] = options[:user_id]
    survey_result[:rating] = options[:rating]
    survey_result.save
    survey_result
  end

  def create_survey_remark(survey_result_id, options = {})
    survey_remark = @account.survey_remarks.build(survey_result_id: survey_result_id, note_id: options[:note_id])
    survey_remark.save
    survey_remark
  end

  def create_survey_question(options = {})
    survey_question = @account.surveys.find_by(id: options[:survey_id]).survey_questions.build
    survey_question[:question] = Faker::Lorem.words(number: 10).join(" ")
    survey_question[:question_type] = options[:question_type] || 1
    survey_question[:position] = options[:question_type] || 1
    survey_question[:question_properties] = options[:question_properties] || 0
    survey_question.save
    survey_question
  end

  def create_survey_question_choice(options = {})
    survey_question_choice = @account.surveys.find_by(id: options[:survey_id]).survey_questions.find_by(id: options[:survey_question_id]).survey_question_choices.build
    survey_question_choice[:option] = Faker::Lorem.words(number: 10).join(" ")
    survey_question_choice[:position] = options[:position]
    survey_question_choice[:emoticon] = options[:emoticon] || nil
    survey_question_choice[:rating] = options[:rating] || nil
    survey_question_choice.save
    survey_question_choice
  end

  def update_survey_config survey
    survey.config[:options][0][:code] = 101
    survey.config[:options][0][:text] = "GOOD"
    survey.config[:options][1][:code] = 301
    survey.config[:options][1][:text] = "BAD"
    survey.config[:options][1][:question] = "How can we improve your experience?"
    survey.config[:options_count] = 2
    survey.save!
    survey
  end

  def submit_ticket_survey(ticket)
    s_handle = create_survey_handle(ticket, rand(1..4))
    s_handle.create_survey_result(Survey::SURVEY_CODES.first[0])
    s_handle.survey_result.add_feedback(Faker::Lorem.sentence)
  end

  def create_csat_survey_result(ticket, contact: nil)
    SurveyResult.create_for_survey_trigger(ticket, ss_survey_response(ticket, contact: contact))
  end

  def ss_survey_response(ticket, contact: nil)
    contact ||= ticket.requester
    {
      'created_at' => "#{Time.zone.now}",
      'updated_at' => "#{Time.zone.now}",
      'external_contact_id' => contact.id.to_s,
      'survey_id' => "#{Faker::Number.number(digits: 5).to_i}",
      'response_id' => "#{Faker::Number.number(digits: 5).to_i}",
      'question_answers_based_on_ids' => {
        "#{SecureRandom.uuid}" => nil,
        "#{SecureRandom.uuid}" => nil
      }
    }
  end

  def ss_survey_response_with_all_type_of_questions
    [
      {
        'question' => 'Single choice question',
        'answer' => 'Choice 2',
      },
      {
        'name' => 'Q_35ycq',
        'question' => 'R1',
        'labels' => %w[Verydissatisfied Dissatisfied Neutral Satisfied Very satisfied]
      },
      {
        'question' => 'Low and high labels',
        'answer' => 4,
        'labels' => %w[Dissatisfied Dissatisfied Neutral Satisfied Satisfied]
      },
      {
        'question' => 'Mutliselect answer',
        'answer' => %w[Choice 2 Choice 3 Choice 1],
        'others_answer' => 'test others'
      },
      {
        'question' => 'Message question',
        'answer' => 'Message',
        'labels' => ['Begin']
      }
    ] + survey_response_with_yes_no_question
  end

  def survey_response_with_yes_no_question
    [
      {
      'question' => 'Yes / No question',
      'answer' => false,
      'labels' => %w[No Yes]
      },
      {
        'question' => 'Yes / No question',
        'answer' => true,
        'labels' => %w[No Yes]
      }
    ]
  end

  def disable_active_survey
    return unless Survey.active
    survey = Survey.active
    survey.active = false
    survey.save!
  end
end
