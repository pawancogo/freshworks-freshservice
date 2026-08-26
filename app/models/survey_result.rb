class SurveyResult < ApplicationRecord

  include JwtUtil
  self.primary_key = :id
  attr_accessor :extracted_rating
  # include Va::Observer::Util - below already includes this
  include Va::Observer::TicketObserverUtil
  include Va::Observer::CommonWorkflowUtil
  include ::UtilityConcerns::CentralService
  include ::GamificationConcerns::Quest
  include ::GamificationConcerns::Score

  NOTIFICATION_VS_SEND_WHILE = {
    EmailNotification::TICKET_RESOLVED => Survey::RESOLVED_NOTIFICATION,
    EmailNotification::TICKET_CLOSED => Survey::CLOSED_NOTIFICATION
  }

  CSAT_NPS_RATING = {
    'detractor' => 301,
    'passive' => 201,
    'promoter' => 101,
    'negative' => 301,
    'neutral' => 201,
    'positive' => 101
  }

  RESPOND_CONDITION = 'rating IS NOT NULL or response_data IS NOT NULL'

  belongs_to_account
  has_one :survey_remark, dependent: :destroy
  belongs_to :remark_note, :class_name => 'Helpdesk::Note'

  belongs_to :surveyable, polymorphic: true

  belongs_to :survey,class_name: 'Survey'
  
  belongs_to :agent, -> { where(deleted: false) }, class_name: 'User', foreign_key: :agent_id
  belongs_to :customer,class_name: 'User', foreign_key: :customer_id
  belongs_to :group,class_name: 'Group', foreign_key: :group_id

  after_save :update_ticket_rating, if: -> { responded? }
  before_save :update_observer_events, if: -> { responded? }
  after_commit :filter_observer_events, on: [:create,:update], if: [:user_present?, :rating?, :rating_updated? ]
  # after_commit :enqueue_workflow_job, on: [:create,:update], if: [:rating?, :rating_updated? ]
  after_commit :trigger_workflow, on: [:create, :update]

  scope :recently_rated, -> { where(Survey::RESPOND_CONDITION).order("updated_at DESC").limit(1) }

  scope :recent_response_for_user, ->(user_id) {
    where("#{SurveyResult::RESPOND_CONDITION} AND customer_id = ?", user_id)
      .order(created_at: :desc)
      .limit(1)
  }

  scope :recently_rated_by_users, -> {
    recently_rated_ids = select('customer_id, account_id, MAX(updated_at) AS max_updated_at')
      .where(SurveyResult::RESPOND_CONDITION)
      .group(:customer_id, :account_id)
    joins(["INNER JOIN (#{recently_rated_ids.to_sql}) AS `max_results`
      ON `survey_results`.`customer_id` = `max_results`.`customer_id`
      AND `survey_results`.`updated_at` = `max_results`.`max_updated_at`
      AND `survey_results`.`account_id` = `max_results`.`account_id`",
      'INNER JOIN `users` ON `users`.`id` = `survey_results`.`customer_id`
      AND `users`.`account_id` = `survey_results`.`account_id`'])
  }

  central_publishable central_target: :survey_result, blueprint: SurveyResultBlueprint

  scope :agent, lambda { |conditional_params|
    joins('INNER JOIN `users` ON `users`.`id` = `survey_results`.`agent_id` AND `users`.`deleted` = 0
      AND `users`.`account_id` = `survey_results`.`account_id`')
    .where(conditional_params)
    .select('users.id as id, CONCAT_WS(" ",users.name,users.string_uc02) as name, 
      survey_results.rating as rating, users.job_title as title, count(*) as total')
    .group('survey_results.agent_id, survey_results.rating')
    .order('name')
  }
  scope :group_scope, lambda { |conditional_params| 
    joins('INNER JOIN `groups` ON `groups`.`id` = `survey_results`.`group_id`
      AND `groups`.`account_id` = `survey_results`.`account_id`')
    .where(conditional_params)
    .select('group_id as id, `groups`.name as name, survey_results.rating as rating,
      `groups`.description as title,count(*) as total')
    .group('survey_results.group_id, survey_results.rating')
    .order('name')
  }

  scope :portal, lambda { |conditional_params| 
    joins(:account)
    .where(conditional_params)             
    .select('account_id as id, accounts.name as name, survey_results.rating as rating, 
      accounts.full_domain as title, count(*) as total')
    .group('survey_results.account_id, survey_results.rating')
    .order('name')
  }

  scope :remarks, lambda { |conditional_params|
    where(conditional_params)
    .preload(:remark_note, :surveyable, :customer)
    .order('survey_results.created_at DESC')
  }

  def add_feedback(feedback)
    plain_feedback = Nokogiri::HTML(feedback.to_s).text
    note = surveyable.notes.build({
      user_id: customer_id,
      note_body_attributes: { body: plain_feedback, body_html: feedback},
      source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["feedback"],
      incoming: true,
      private: false
    })
    
    note.account_id = account_id
    note.save_note
    
    self.update(remark_note_id: note.id)
         
  end

  def responded?
    rating? || extracted_rating.present?
  end

  def happy?
    relevant_rating = (csat_survey_response? || old_survey_version?) ? rating : extracted_rating
    emotion_match?(relevant_rating, Survey::HAPPY)
  end

  def unhappy?
    relevant_rating = (csat_survey_response? || old_survey_version?) ? rating : extracted_rating
    emotion_match?(relevant_rating, Survey::UNHAPPY)
  end
  
  def get_small_img_class
        if happy?
           return "happy-smily-small"
        elsif unhappy?
           return "unhappy-smily-small"
        else
           return "neutral-smily-small"
        end
  end

  def feedback_text
    if csat_survey_response?
      "#{response_score_data[:acquired_score]}/#{response_score_data[:total_score]}" if response_score_data.present?
    elsif rating && old_survey_version?
      survey&.feedback_text(rating)
    elsif new_survey_version? && response_score_data.present?
      "#{response_score_data[:acquired_score]}/#{response_score_data[:total_score]}"
    end
  end

  def self.generate_reports_list(survey_reports,category,sort_by,survey=nil)
    agents_report = Hash.new
    surv_codes = Survey::SURVEY_CODES[survey.options_count - 2]

    rating_hash = surv_codes.each_with_object({}) do |code, r_hash| 
      r_hash[:rating] ||= {}
      r_hash[:rating][code] = [survey.feedback_text(code), 0]
      r_hash[code] = 0
    end

    survey_reports.each do |report|
      key = report[:id]
      code = report[:rating].to_i

      agents_report[key] ||= {:entity_id=>report[:id], :category => category, :name => report[:name], :title => (report[:title] || ""), :total => 0}.merge(rating_hash.deep_dup)

      agents_report[key][code] = report[:total].to_i
      agents_report[key][:rating][code][1] = report[:total].to_i
      agents_report[key][:total] += report[:total].to_i
    end
    
    if sort_by == "name"
      agents_report.sort_by{|key,value| value[:name]}
    elsif sort_by == "total"
      agents_report.sort_by{|key,value| value[:total]}.reverse
    elsif surv_codes.include?(sort_by.to_i)
      agents_report.sort_by{|key,value| value[sort_by.to_i]}.reverse
    end 
  end                                              
                  
  def as_json(options={})
    options[:except] = [:account_id]
    super options
  end

  def self.create_for_reply(survey,ticket,note,specific_include)
    create_internal(survey,ticket, 
      (specific_include) ? Survey::SPECIFIC_EMAIL_RESPONSE : Survey::ANY_EMAIL_RESPONSE , 
      note)
  end

  def self.create_for_notification(survey,ticket,notification_type)
    send_while = NOTIFICATION_VS_SEND_WHILE[notification_type]
    create_internal(survey,ticket, send_while) if send_while
  end

  def self.create_for_place_holder(survey,ticket)
    create_internal(survey,ticket, Survey::PLACE_HOLDER)
  end

  def self.create_for_survey_trigger(ticket, survey)
    s_result = ticket.survey_results.build
    s_result.agent_id = survey.dig('transaction_context', 'note_user_id') || ticket.responder_id
    s_result.group_id = ticket.group_id
    s_result.workspace_id = ticket.workspace_id
    s_result.created_at = survey['created_at']
    s_result.updated_at = survey['updated_at']
    s_result.customer_id = survey['external_contact_id']
    s_result.response_data = { survey_info: { survey_id: survey['survey_id'], survey_display_id: survey['survey_display_id'], response_id: survey['response_id'], product_meta: survey.dig('meta', 'product_meta'), ss_answer_present: check_ss_answer_presence(survey['question_answers_based_on_ids']) } }
    s_result.save
    s_result
  end

  def self.create_for_support_portal(ticket, survey_id, response_id)
    s_result = ticket.survey_results.build
    s_result.agent_id = ticket.responder_id
    s_result.group_id = ticket.group_id
    s_result.workspace_id = ticket.workspace_id
    s_result.customer_id = ticket.requester_id
    s_result.created_at = Time.now.utc
    s_result.updated_at = Time.now.utc
    s_result.response_data = { survey_info: { survey_id: survey_id, response_id: response_id } }
    insert_manager = Arel::InsertManager.new
    insert_manager.into(SurveyResult.arel_table)
    attrs_to_insert = s_result.attributes.except('id')
    insert_manager.insert(attrs_to_insert.map { |k, v| [SurveyResult.arel_table[k], v] })
    s_result.id = SurveyResult.connection.insert(insert_manager, nil, SurveyResult.primary_key)
    s_result
  end

  def self.check_ss_answer_presence(question_answers)
    question_answers.values.compact.present?
  end

  def generate_survey_token(preview=false,config=nil)
    params = {preview: preview, config: config}
    params = {result_id: self.id, option_count: self.survey.options_count} if self.id
    generate_jwt_token(params)
  end

  def ss_survey_id
    response_data.dig(:survey_info, :survey_id)
  end

  def ss_survey_display_id
    response_data&.dig(:survey_info, :survey_display_id)
  end

  def product_meta
    response_data&.dig(:survey_info, :product_meta)
  end

  def ss_answer_present
    response_data&.dig(:survey_info, :ss_answer_present)
  end

  def ss_response_id
    @ss_response_id ||= response_data&.dig(:survey_info, :response_id)
  end

  def as_blueprint(view: :support_show)
    SurveyResultBlueprint.render_as_json(self, view: view)
  end

  def response_data
    response_data = read_attribute(:response_data)
    return if response_data.nil?
    response_data = Psych.load(response_data)
    response_data.key?(:question_data) ? response_data[:question_data] : response_data
  end

  def response_score_data
    survey_score_data =  survey_score
    return nil if survey_score_data.eql?('-')
    survey_score_data
  end

  def response_data=(value)
    write_attribute(:response_data, Psych.dump(value)) unless value.nil?
  end

  def survey_score
    response_data = read_attribute(:response_data)
    return if response_data.nil?
    response_data = Psych.load(response_data)
    response_data.key?(:score_data) ? response_data[:score_data] : '-'
  end

  def old_survey_version?
    !csat_survey_response? && survey.migrated_survey?
  end

  def new_survey_version?
    !csat_survey_response? && !survey.migrated_survey?
  end

  def question_response_data(result_data)
    question_data = []
    questions_list = survey.survey_questions.includes(:survey_question_choices).where(id: result_data.keys)
    questions_list.each do |question_obj|
      whole_data = {question: { question_text: question_obj.question }}
      if question_obj.question_type.eql?(SurveyConstants::QUESTION_TYPE_BY_VALUE['text'])
        whole_data[:answers] = [{answer_text: result_data.dig(question_obj.id)}]
        question_data << whole_data
      else
        choice_options = question_obj.survey_question_choices.where(id: result_data[question_obj.id]).map { |choice| {answer_text: choice.option} }
        whole_data[:answers] = choice_options
        question_data << whole_data
      end
    end
    question_data
  end

  def rating_for_central
    if rating
      # for CSAT v3, CSAT v3 to CSAT v4 migrated surveys- rating entry will be present in DB
      rating
    elsif response_score_data
      # newly created CSAT v4 survey- rating entry will be present in DB but we need rating for emotion in analytics
      extract_rating_from_score(response_score_data)
      # return nil if total_response_score is 0
    end
  end

  def extract_rating_from_score(score_data)
    percentage = (score_data[:acquired_score].to_f / score_data[:total_score]) * 100
    rating = nil
    Survey::RESPONSE_RANGE.each do |k, v|
      rating = v if k.include?(percentage)
    end
    rating
  end

  def question_response_for_central
    return [] if csat_survey_response?
    result_data = response_data
    all_question_data = []
    if result_data.present?
      questions_list = survey.survey_questions.includes(:survey_question_choices).where(id: result_data.keys)
      questions_list.each do |question_obj|
        question_data = { question: { id: question_obj.id, question: question_obj.question, type: SurveyConstants::QUESTION_TYPE[question_obj.question_type] } }
        if question_obj.question_type.eql?(SurveyConstants::QUESTION_TYPE_BY_VALUE['text'])
          question_data[:text_response] = result_data.dig(question_obj.id)
        else
          choice_options = question_obj.survey_question_choices.where(id: result_data[question_obj.id]).map { |choice| { id: choice.id, options: choice.option, choice_total_score: choice.survey_question.max_score, choice_acquired_score: choice.rating } }
          question_data[:options] = choice_options
        end
        all_question_data << question_data
      end
    end
    all_question_data
  end

  def csat_survey_response?
    ss_response_id.present?
  end

  def not_rated?
    rating.nil? && response_data.nil?
  end

  private

    def push_to_central_v2(params=collect_properties_v2)
      if params[:central_operation] == :destroy
        params[:associations] = self.blueprint.render_as_hash(self, view: :central_associations) 
        params[:associations][:surveyable] = {:id => self.surveyable_id, :_model => :ticket} if params[:associations][:surveyable].blank?
      end
      super(params)
    end

    #Will be removed - Temporary check to avoid delta in deployment
    #timestamp in rediskey is set in utc format 
    def push_to_central_v2?
      return true if csat_survey_response?
      timestamp = BaseRedis.get_key(Itil::RedisKeys::CSAT_ANALYTICS_TIMESTAMP)
      return false unless timestamp.present?
      Time.zone.now.utc > Time.parse(timestamp)
    end

    def emotion_match?(attr, emotion)
      (attr == emotion || (attr / 100 == emotion)) if attr
    end

    def self.create_internal(survey,ticket,send_while, note = nil)
      return nil unless survey.can_send?(ticket, send_while)

      s_result = ticket.survey_results.build
      s_result.survey_id = survey.id
      s_result.customer_id = ticket.requester_id
      s_result.agent_id = note ? note.user_id : ticket.responder_id
      s_result.group_id = ticket.group_id
      s_result.response_note_id = note.id if note
      s_result.workspace_id = ticket.workspace_id
      s_result.save
      s_result
    end                                                 

    def rating_updated?
      return true if transaction_include_any_action?([:create]) ||
          transaction_include_any_action?([:update]) && (previous_changes.include?(:rating) && (csat_survey_response? || old_survey_version?)) || (previous_changes.include?(:response_data) && new_survey_version? )
      false
    end

    def update_ticket_rating
      return unless surveyable.is_a? Helpdesk::Ticket
      rating = self.rating || extracted_rating
      surveyable.st_survey_rating= Survey.get_mood(rating)
      surveyable.survey_rating_updated_at= updated_at
      surveyable.save
    end
    
    # VA - Observer Rule 
    def update_observer_events
      return unless surveyable.instance_of? Helpdesk::Ticket
      rating = self.rating || extracted_rating
      @model_changes = { :customer_feedback => Survey.get_mood(rating) }
    end

    def trigger_workflow
      enqueue_workflow_job if (rating.present? && rating_updated?) || (extracted_rating.present? && new_survey_version?)
    end
end
