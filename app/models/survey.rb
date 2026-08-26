# frozen_string_literal: true
class Survey < ApplicationRecord
  include SanitizeSerializeValues
  include ::InstanceManagementConcerns::SandboxConcern

  self.primary_key = :id
  include Reports::ActivityReport
  include ::UtilityConcerns::CentralService
  include Workspace::ModelMethods
  serialize :config, Hash
  handle_sandbox_operation

  RESPOND_CONDITION = "rating IS NOT NULL or response_data IS NOT NULL"

  ANY_EMAIL_RESPONSE = 1
  RESOLVED_NOTIFICATION = 2
  CLOSED_NOTIFICATION = 3
  SPECIFIC_EMAIL_RESPONSE = 4
  PLACE_HOLDER = 5

  #customer rating
  HAPPY = 1
  NEUTRAL = 2
  UNHAPPY = 3

  # its used to extract emotion from score of a survey result
  RESPONSE_RANGE = {
      0..40 => 301,
      41..60 => 201,
      61..100 => 101
  }

  SURVEY_CODES = [
    [101,301],
    [101,201,301],
    [101,102,301,302],
    [101,102,201,301,302]
  ].freeze

  CUSTOMER_RATINGS = {
    HAPPY => 'happy',
    NEUTRAL => 'neutral',
    UNHAPPY => 'unhappy'
  }

  CUSTOMER_RATINGS_BY_TOKEN = CUSTOMER_RATINGS.invert

  FILTER_BY_ARR = [
    ["itil.reports.survey_reports.filter.agent", :agent] ,
    ["itil.reports.survey_reports.filter.group", :group] ,
    ["itil.reports.survey_reports.filter.helpdesk", :company]
  ]

  AGENT = "agent"
  GROUP = "group"
  OVERALL = "company"

  LIST = "list"

  SURVEY_STATE = {
    active: 1,
    inactive: 0
  }

  FEEDBACK_OPTIONS_V4 = [
      {id: 101, name: "", sentiment: CUSTOMER_RATINGS[HAPPY]},
      { id: 201, name: "", sentiment: CUSTOMER_RATINGS[NEUTRAL]},
      {id:301, name: "", sentiment: CUSTOMER_RATINGS[UNHAPPY]}
  ]

  xss_sanitize  :only => [:name], :plain_sanitizer => [:name]
  #unsanitize has to be done for viewing the survey
  before_save :sanitize_config_data
  before_create :remove_survey_migrated_info

  central_publishable central_target: :survey, blueprint: SurveyBlueprint

  after_commit :clear_cache
  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  belongs_to :user
  has_many :survey_handles, :dependent => :destroy
  has_many :survey_results, :dependent => :destroy
  has_many :survey_questions, -> { where(deleted: false).order(:position) }, dependent: :destroy
  has_many :all_questions, -> { order(:position) }, class_name: 'SurveyQuestion'
  has_one :thanks_img, as: :attachable, class_name: 'Helpdesk::Attachment', dependent: :destroy
  accepts_nested_attributes_for :survey_questions
  after_commit :survey_serv_data_sync

  scope :order_by_position, -> { order(:position) }
  scope :active_surveys, lambda { where(active: SURVEY_STATE[:active] ) }
  scope :by_send_while, lambda { |s| where(send_while: s ) }

  handle_record_not_unique(index: "index_surveys_on_account_id_and_name", message: { name: :taken })

  [:question, :options, :thanks_msg].each do |config_name|
    define_method "#{config_name}" do
      config[config_name]
    end
  end

  # used in support portal
  def option_list
    return unless config[:options].present?
    config[:options].each_with_object([]) do |option, arr|
      arr << { code: option[:code],
               text: option[:text],
               follow_up_question: option[:question]}
    end
  end

  def can_send_v4?(ticket, s_while)
    regulated?(self, ticket.requester, s_while) && ((ticket.requester && !ticket.requester.agent?) || account.agent_survey?) && ((send_while == s_while) || s_while == PLACE_HOLDER)
  end
  alias_method :can_send?, :can_send_v4?

  #Used for Survey central push payload
  def feedback_options
      if migrated_survey?
        option_choices = []
        return option_choices if primary_question.nil?
        primary_choices = primary_question.all_choices
        primary_choices.each do |primary_choice|
          option_choices << { id: primary_choice.emoticon, name: primary_choice.option , sentiment: CUSTOMER_RATINGS[Survey.get_mood(primary_choice.emoticon)] }
        end
        return option_choices
      else
        FEEDBACK_OPTIONS_V4
      end
  end

  def valid_rating?(rating)
    config[:options].detect{|r| r[:code] == rating}.present?
  end

  def self.satisfaction_survey_html(ticket)
      survey = Survey.matching_survey(ticket, Survey::PLACE_HOLDER)
      survey_result = SurveyResult.create_for_place_holder(survey, ticket) if survey
      jwt_token = survey_result.generate_survey_token if survey_result
      SurveyHelper.render_content_for_placeholder({ ticket: ticket,
                                       survey: survey,
                                       token: jwt_token,
                                       surveymonkey_survey: nil})
  end

  def self.preview_survey_html(ticket)
    survey = Survey.matching_survey(ticket, Survey::PLACE_HOLDER)
    return unless (survey && survey.can_send?(ticket, Survey::PLACE_HOLDER))
    ticket = Helpdesk::Ticket.new
    survey_result = SurveyResult.new
    data = survey.config
    data[:id] = survey.id
    jwt_token = survey_result.generate_survey_token(true, data)
    SurveyHelper.render_content_for_placeholder({ ticket: ticket,
                                       survey: survey,
                                       token: jwt_token,
                                       surveymonkey_survey: nil})

  end

  def self.get_mood(rating)
    (rating >= 1 && rating <= 3) ? rating : rating / 100
  end

  def self.survey_names
    [
      [ HAPPY, I18n.t("js_translations.survey.range.positive") ],
      [ NEUTRAL, I18n.t("js_translations.survey.range.neutral") ],
      [ UNHAPPY, I18n.t("js_translations.survey.range.negative") ]
    ]
  end

  def self.extract_token(str)
    /support\/surveys\/(.*?)\//.match(str)
  end
  def title(rating)
        if rating == CUSTOMER_RATINGS[HAPPY]
           self.happy_text.downcase
        elsif rating == CUSTOMER_RATINGS[UNHAPPY]
           self.unhappy_text.downcase
        else
           self.neutral_text.downcase
        end
  end

  def options_count
      migrated_survey? ? primary_question_choices&.count : 0
  end

  def feedback_question(option_id)
    config[:options].detect{ |r| r[:code] == option_id}.try(:[],:question).present?
  end

  def feedback_text(option_id)
      return "" unless migrated_survey?
      choice = primary_question_choices&.detect { |c| c.emoticon == option_id }
      choice&.option
  end

  def results_count
    survey_response.count
  end

  def survey_response
    survey_results.where(Survey::RESPOND_CONDITION)
  end

  def self.active
    key = get_memcache_key
    MemcacheKeys.fetch(key) {
      self.find_by(active: true)
    }
  end

  def self.get_memcache_key
      MemcacheKeys.key(:active_csat_survey, Account.current.id)
  end

  def as_blueprint(view: :support_show, rating: nil)
    SurveyBlueprint.render_as_json(self, view: view, rating: rating)
  end

  def condition_data
    config.dig(:condition_data)
  end

  def widget_questions
    survey_questions.where(question_type: [SurveyConstants::QUESTION_TYPE_BY_VALUE['single_select'],
                                           SurveyConstants::QUESTION_TYPE_BY_VALUE['rating_star']])
  end

  def self.matching_survey(evaluate_on, email_type)
    current_account = Account.current
    active_surveys = evaluate_on.workspace.surveys.active_surveys
    if email_type == PLACE_HOLDER
      surveys = Workspace.ws_execution_rules_order(active_surveys)
    else
      send_while = SurveyResult::NOTIFICATION_VS_SEND_WHILE[email_type] || email_type
      surveys = Workspace.ws_execution_rules_order(active_surveys.by_send_while(send_while))
    end
    surveys.each do |survey|
      condition_data = survey.condition_data&.deep_symbolize_keys
      return survey unless condition_data.present?
      if condition_data.is_a?(Hash)
        condition_data.deep_symbolize_keys!
        match_type = condition_data.keys.first
        return survey if RuleEngine::NestedCondition.new(evaluate_on, match_type.to_sym).process_block(condition_data[match_type])
      end
    end
    return nil
  end

  def valid_survey?
    survey_questions.present?
  end

  def migrated_survey?
    config.key?(:primary_question_id)
  end

  def primary_question
    qid = config[:primary_question_id]
    survey_questions&.find_by(id: qid)
  end

  def old_survey_version?
    migrated_survey?
  end

  def migrated_question_ids
    ids = []
    if config[:primary_question_id].present?
      ids = [config[:primary_question_id]]
      followup_question_ids = config[:followup_map].present? ? config[:followup_map].values : []
      ids.concat(followup_question_ids)
    end
    ids
  end

  def regulate_count
    config.dig(:regulate)&.dig(:count)
  end

  def regulate_expiry
    config.dig(:regulate)&.dig(:expiry)
  end

  def regulated?(current_survey, user, s_while)
    return true unless SurveyResult::NOTIFICATION_VS_SEND_WHILE.value?(s_while)
    regulate_config_count = regulate_count.to_i
    return true unless regulate_config_count.present? && regulate_config_count.positive? && regulate_config_count != 1
    redis_key = regulate_survey_key(Account.current, current_survey, user)
    redis_value = get_tickets_redis_key(redis_key)
    if redis_value.nil?
      # returns true implicitly
      set_tickets_redis_key(redis_key, 0, regulate_expiry.to_f.days.seconds.to_i)
    else
      # returns true when incremented value is modulo of regulate_count, otherwise false.
      increment_tickets_redis_key(redis_key) % regulate_config_count == 0
    end
  end

  def survey_rule_response
    response = {}
    rules = config.dig(:rule_data)
    rules.each do |rule|
      condition = rule['condition'][0]
      c_name = condition['name'].to_i
      question = survey_questions.find_by(id: c_name)
      next unless question
      hide_ids, show_ids = evaluate_action(rule['action'], c_name)
      response_hash = {}
      response_hash['hide'] = hide_ids.flatten
      response_hash['show'] = show_ids.flatten
      next if response_hash['hide'].empty? && response_hash['show'].empty?
      choice_ids = evaluate_condition(condition, question.survey_question_choices.ids)
      choice_ids.each do |ch|
        label_key = c_name.to_s + '_' + ch.to_s
        if response[label_key].present?
          (response[label_key]['hide'] << response_hash['hide']).flatten!
          (response[label_key]['show'] << response_hash['show']).flatten!
        else
          response[label_key] = response_hash
        end
      end
    end
    response
  end

  def evaluate_action(rule_actions, c_name)
    hide_ids = []
    show_ids = []
    q_ids = survey_questions.ids
    rule_actions.each do |action|
      action_id = action['value'].to_i
      action_name = action['name']
      next if c_name == action_id
      if action_name == SurveyConstants::RULES_ACTION_OPERATORS_BY_VALUE['hide']
          hide_ids.push(action_id)
      elsif action_name == SurveyConstants::RULES_ACTION_OPERATORS_BY_VALUE['show']
        show_ids.push(action_id)
      elsif action_name == SurveyConstants::RULES_ACTION_OPERATORS_BY_VALUE['jump_to']
        start_index = q_ids.index(c_name) + 1
        end_index = q_ids.index(action_id) - 1
        hide_ids.push(q_ids[start_index..end_index])
      end
    end
    return hide_ids, show_ids
  end

  def evaluate_condition(condition, all_choices)
    choice_ids = []
    c_value = Array(condition["value"]).map(&:to_i)
    case condition['operator']
    when SurveyConstants::RULES_CONDITION_OPERATORS_BY_VALUE['is'], SurveyConstants::RULES_CONDITION_OPERATORS_BY_VALUE['includes']
      choice_ids = c_value
    when SurveyConstants::RULES_CONDITION_OPERATORS_BY_VALUE['is_not'], SurveyConstants::RULES_CONDITION_OPERATORS_BY_VALUE['does_not_include']
      choice_ids = all_choices - c_value
    when SurveyConstants::RULES_CONDITION_OPERATORS_BY_VALUE['is_empty']
      choice_ids = [0]
    when SurveyConstants::RULES_CONDITION_OPERATORS_BY_VALUE['is_not_empty']
      choice_ids = all_choices.present? ? all_choices : [-1] # to handle is_not_empty for text based
    end
    choice_ids
  end

  # Account Clone sync related callbacks starts here
  def trigger_sb_post_delete
    get_model_changes
    trigger_sb_central_changes
  end

  def trigger_sb_central_changes
    push_to_central_v2
  end

  private

  # Handled for clone scenario
  def remove_survey_migrated_info
    return unless account.itsm_csat_migration_sync?
    config.delete(:survey_migrated_info) if config.present?
  end

  def survey_serv_data_sync
    return unless account.itsm_csat_migration_sync?
    migrate_params = { account_id: account_id, survey_id: id, workspace_id: workspace_id, action: current_action }
    # survey data migration to survey serv platform
    if current_action.eql?(:destroy)
      migrate_params[:migrated_info] = config.dig(:survey_migrated_info)
      SidekiqWorker.enqueue(Csat::SurveyMigrationWorker, migrate_params)
    elsif current_action.eql?(:create)
      SidekiqWorker.enqueue(Csat::SurveyMigrationWorker, migrate_params)
    else
      SidekiqWorker.enqueue_in(30.seconds, Csat::SurveyMigrationWorker, migrate_params)
    end
  end

  def current_action
    if transaction_include_any_action?([:create])
      :create
    elsif destroyed?
      :destroy
    else
      :update
    end
  end

    def disable_active_survey
      active_survey = Survey.active
      return if active_survey.nil?
      active_survey.active = false 
      active_survey.save
    end

    def clear_cache
      key = Survey.get_memcache_key
      MemcacheKeys.delete_from_cache(key)
    end

    def sanitize_config_data 
     sanitize_hash_values config
    end

    def regulate_survey_key(current_account, survey, user)
      REGULATE_SURVEY_CONFIG % {account_id: current_account.id, survey_id: survey.id, user_id: user.id }
    end

    def primary_question_choices
      primary_question&.survey_question_choices
    end

  include Itil::SaveModelChanges
  include Redis::RedisKeys
  include Redis::TicketsRedis
end
