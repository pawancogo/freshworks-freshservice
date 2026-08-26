require 'va/condition'
require 'va/action'
class VaRule < ApplicationRecord

  self.primary_key = :id
  include Cache::Memcache::VaRule
  include Va::Config
  include Enrichment::ActivityServices::Helper
  include Workspace::ModelMethods
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern

  TICKET_CREATED_EVENT = { ticket_action: :created }
  CASCADE_DISPATCHR_DATA  = [
    [ :first, "dispatch.no_cascade",    0 ],
    [ :all,   "dispatch.cascade",        1 ] 
  ]

  OBSERVER_RULES = [
    OBSERVER_RULE,
    PROBLEM_OBSERVER_RULE,
    CHANGE_OBSERVER_RULE,
    RELEASE_OBSERVER_RULE
  ]

  DISPATCHR_RULES = [
    BUSINESS_RULE,
    CHANGE_VA_RULE
  ]

  MODULE_HASH = {
    OBSERVER_RULE => :ticket,
    BUSINESS_RULE => :ticket,
    PROBLEM_OBSERVER_RULE => :problem,
    CHANGE_OBSERVER_RULE => :change,
    RELEASE_OBSERVER_RULE => :release,
    CHANGE_VA_RULE => :change,
    SUPERVISOR_RULE => :ticket
   }

  ASSOCIATED_MODULES_HASH = {
    ticket: [:ticket],
    problem: [:problem,:ticket],
    change: [:change,:problem],
    release: [:release,:change]
  }

  SUP_EXEC_BASED_ON = { calendar_hrs: 1, business_hrs: 2 }

  SUPERVISOR_TIME_FILTERS = %w(date_time date_time_custom_status)

  ASYNC_ACTIONS = ["add_task", "add_comment"]
  EMAIL_ASYNC_ACTIONS = ["send_email_to_requester","send_email_to_agent","send_email_to_group"].freeze
  INLINE_COMMENT_LIMIT = 3
  ADD_COMMENT = "add_comment".freeze
  ADD_TASK = "add_task".freeze

  serialize :filter_data
  serialize :action_data
  xss_sanitize only: [:name,:description], plain_sanitizer: [:name,:description]
  validates_presence_of :name, :rule_type
  validates :name, uniqueness: { scope: [:account_id, :rule_type] } , if: :name_unique_key_validate?
  validate :has_events?, :has_conditions?, :has_actions?, :has_safe_conditions?
  
  before_save :set_encrypted_password, :clean_email_body
  after_commit :clear_observer_rules_cache, if: :observer_rule?
  after_commit :clear_api_webhook_rules_from_cache, if: :api_webhook_rule?

  attr_writer :conditions, :actions, :events, :performer
  attr_accessor :triggered_event, :async_actions_set

  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  validate :validate_name_uniqueness, :validate_add_note_action, on: [:create, :update], if: -> { supervisor_rule? }
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  has_one :app_business_rule, class_name: 'Integrations::AppBusinessRule'
  has_one :installed_application, class_name: 'Integrations::InstalledApplication', through: :app_business_rule

  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  scope :observer_rules, -> { active.where(rule_type: OBSERVER_RULE).order(:position) }
  scope :api_webhook_rules, -> { active.where(rule_type: API_WEBHOOK_RULE).order(:position) }

  SLACK_DESTROY_EVENTS = ['slack_create', 'slack_update', 'slack_note'].deep_freeze
  private_constant(:SLACK_DESTROY_EVENTS)
  
  scope :slack_destroy, -> { where(name: SLACK_DESTROY_EVENTS) }

  scope :observer_biz_rules, -> { 
    where("va_rules.rule_type" => [INSTALLED_APP_BUSINESS_RULE], "va_rules.active" => true)
    .order("va_rules.position")
  }
  # to-do:ESM - planning to deprecate this in ESM.
  JOINS_HASH = {
    helpdesk_schema_less_tickets: " inner join helpdesk_schema_less_tickets on 
      helpdesk_tickets.id = helpdesk_schema_less_tickets.ticket_id 
      and helpdesk_tickets.account_id = helpdesk_schema_less_tickets.account_id",
    helpdesk_ticket_states: " inner join helpdesk_ticket_states on 
      helpdesk_tickets.id = helpdesk_ticket_states.ticket_id 
      and helpdesk_tickets.account_id = helpdesk_ticket_states.account_id",
    users: " inner join users on 
      helpdesk_tickets.requester_id = users.id  and users.account_id = 
      helpdesk_tickets.account_id ",
    flexifields: ' left join flexifields on helpdesk_tickets.id =
      flexifields.flexifield_set_id  and helpdesk_tickets.account_id = 
      flexifields.account_id',
    departments: " left join itil_departments on  helpdesk_tickets.#{TicketConstants::DEPARTMENT_ID_COLUMN} = 
      itil_departments.id and itil_departments.account_id = helpdesk_tickets.account_id",
    helpdesk_ticket_ms_values: " left join helpdesk_ticket_ms_values on helpdesk_tickets.id =
      helpdesk_ticket_ms_values.ticket_id  and helpdesk_tickets.account_id = helpdesk_ticket_ms_values.account_id",
    helpdesk_ticket_additional_data: " left join helpdesk_ticket_additional_data on helpdesk_tickets.id =
      helpdesk_ticket_additional_data.ticket_id and helpdesk_tickets.account_id = helpdesk_ticket_additional_data.account_id",
    helpdesk_ticket_text_field_data: " left join helpdesk_ticket_text_field_data on helpdesk_tickets.id =
      helpdesk_ticket_text_field_data.ticket_id  and helpdesk_tickets.account_id = helpdesk_ticket_text_field_data.account_id",
    contact_field_data: " inner join contact_field_data on contact_field_data.user_id = helpdesk_tickets.requester_id and contact_field_data.account_id = helpdesk_tickets.account_id"
  }
  
  def filter_data
    (observer_rule? || api_webhook_rule?) ? read_attribute(:filter_data).symbolize_keys : read_attribute(:filter_data)
  end

  # :nocov:
  def performer
    @performer ||= Va::Performer.new(filter_data[:performer].symbolize_keys)
  end
  # :nocov:

  def events
    @events ||= filter_data[:events].collect{ |e| RuleEngine::Event.new(e.symbolize_keys, MODULE_HASH[self.rule_type]) }
  end

  def conditions
    @conditions ||= filter_array.collect{ |f| f.symbolize_keys!; RuleEngine::Condition.new(f, ((f[:evaluate_on] && f[:evaluate_on].to_sym) || MODULE_HASH[self.rule_type])) }
  end

  def actions
    @actions ||= action_data.collect{ |act_hash| deserialize_action act_hash }
  end
  
  def deserialize_action(act_hash)
    act_hash.symbolize_keys!
    RuleEngine::Action.new(act_hash, rule: self)
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  # :nocov:
  def check_events doer, evaluate_on, current_events
    if rule_type == OBSERVER_RULE
      return unless performer.matches? doer, evaluate_on  
    end  
    is_a_match = event_matches? current_events, evaluate_on
    pass_through evaluate_on, nil, doer if is_a_match
  end
  # :nocov:

  def event_matches? current_events, evaluate_on
    Rails.logger.debug "INSIDE event_matches? WITH evaluate_on : #{evaluate_on.id}, va_rule #{self.id}"
    events.each do  |e|
      if e.event_matches?(current_events, evaluate_on)
        @triggered_event = {e.name => current_events[e.name]}
        return true
      end
    end
    return false
  end

  # :nocov:
  def pass_through(evaluate_on, actions=nil, doer=nil)
    Rails.logger.debug "INSIDE pass_through WITH evaluate_on : #{evaluate_on.id}, actions #{actions}, va_rule #{self.id}"
    is_a_match = matches(evaluate_on, actions)
    trigger_actions(evaluate_on, doer) if is_a_match
    return evaluate_on if is_a_match
    return nil
  end
  
  def matches(evaluate_on, actions=nil)
    return true if conditions.empty?
    Rails.logger.debug "INSIDE matches WITH conditions : #{conditions.inspect}, actions #{actions}, va_rule #{self.id}"
    s_match = match_type.to_sym   
    to_ret = false
    conditions.each do |c|
      begin
        current_evaluate_on = custom_eval(evaluate_on, c.evaluate_on_type)
        to_ret = !current_evaluate_on.nil? ? c.matches(current_evaluate_on, actions)  : false
        
        return true if to_ret && (s_match == :any)
        return false if !to_ret && (s_match == :all) #by Shan temp
      rescue => e
        NewRelic::Agent.notice_error(e, { account_id: self.account_id, evaluate_on: current_evaluate_on.class.name,
          evaluate_on_id: current_evaluate_on.id, va_rule_id: self.id})
        return false if s_match == :all
      end
    end
    to_ret
  end

  def custom_eval(evaluate_on, key)
    case key.to_s.to_sym
    when :ticket
      evaluate_on
    when :requester
      evaluate_on.requester
    else
      evaluate_on # for backward compatibility
    end
  end
  # :nocov:

  def negation_query
    query_strings = []
    params = []
    c_operator = RuleEngine::VaConfig::NEGATE_CONDITION_OPERATOR
    negatable_conditions.each do |c|
      next if workspace.memoized_archived_ticket_fields[c.key].present?
      c_query = serialised_fields?(c) ? c.filter_json_query(@field.prefered_ff_col) : c.filter_query
      query_strings << c_query.shift
      params = params + c_query
    end
    query_strings = ([ query_strings.join(c_operator) ] + params) unless query_strings.empty?
    query_strings
  end

  # specific to scenario automations
  def compute_async_actions
    @async_actions_set ||= begin
    async_actions_set = Set[]
    comment_count = 0

    action_data.each do |item|
      if item[:name].eql?(ADD_COMMENT)
        comment_count += 1
      elsif item[:name].eql?(ADD_TASK)
        async_actions_set.add(ADD_TASK)
      elsif EMAIL_ASYNC_ACTIONS.include?(item[:name])
        async_actions_set.add(item[:name])
      end
    end

    async_actions_set.add(ADD_COMMENT) if comment_count > INLINE_COMMENT_LIMIT
    async_actions_set
    end
  end

  def trigger_scenario(evaluate_on, doer=nil, execute_type=:all)
    RuleEngine::Action.initialize_activities
    return false unless check_user_privilege
    is_async_actions = false
    if execute_type.eql?(:inline)
      compute_async_actions
      @actions.delete_if do |action|
        is_async_actions = true if action.act_hash[:name].in?(async_actions_set)
      end
    elsif execute_type.eql?(:async)
      compute_async_actions
      @actions = @actions.select{|rule| rule.act_hash[:name].in?(async_actions_set)}
    end
    actions = perform_action(evaluate_on, doer, triggered_event)
    if is_async_actions
      if (async_actions_set.include?(ADD_TASK) && async_actions_set.include?(ADD_COMMENT))
        notification = 'automations.task_note_queued'
      elsif async_actions_set.include?(ADD_COMMENT)
        notification = 'automations.only_note_queued'
      elsif async_actions_set.include?(ADD_TASK)
        notification = 'automations.only_task_queued'
      end
      if EMAIL_ASYNC_ACTIONS.detect {|email_action| async_actions_set.include?(email_action)}
        email_notification = 'automations.send_mail_queued'
      end
      if execute_type.eql?(:inline)
        Thread.current[:scenario_action_log] << I18n.t(notification) if notification
        Thread.current[:scenario_action_log] << I18n.t(email_notification) if email_notification
      end
    end
    actions
  end

  def trigger_actions(evaluate_on, doer=nil)
    RuleEngine::Action.initialize_activities
    return false unless check_user_privilege
    @triggered_event ||= TICKET_CREATED_EVENT
    # :nocov:
    if observer_rule? && target.eql?("associated_child_tickets".freeze)
      if @triggered_event.has_key?(:child_ticket_added) #in future we can have separate handler class for association add event, and set some accessor to the evaluate_on
        child_ticket = account.tickets.find @triggered_event[:child_ticket_added]
        perform_action(child_ticket, doer, triggered_event)
      else
        evaluate_on.minor_tickets.each do |child_ticket|
          perform_action(child_ticket, doer, triggered_event) #not saving child tickets as for now we have only one action 'add_watcher'
        end
      end
      # :nocov:
    else
      perform_action(evaluate_on, doer, triggered_event)
    end
  end

  def perform_action(perform_action_on, doer, triggered_event)
    @action_changes = nil
    actions_performed = []
    actions.each do |a|
      Rails.logger.debug "Calling trigger of RuleEngine::Action with evaluate_on #{perform_action_on.id}, va_rule #{self.id}, key #{a.action_key}, value #{a.value}"
      status = a.trigger(perform_action_on, doer, triggered_event)
      actions_performed.push(a.act_hash) if status# != Va::Action::EXECUTION_FAILURE
    end
    perform_action_on.system_changes =  collect_action_changes(perform_action_on,actions_performed) if perform_action_on.instance_of?(Helpdesk::Ticket) && !actions_performed.empty?
  end

  def serialised_fields?(condition)
    @field = Account.current.memoized_non_filterable_ticket_fields_by_name[condition.key]
    @field&.serialized_ticket_field?
  end

  def supervisor_arcade_conditions # modifying supervisor_arcade_conditions to select non_time_filter conditions if it's bhrs
    filter_values = (@based_on_bhrs && match_type == 'all') ? filter_conditions(:non_time_filters, true) : filter_array
    @conditions ||= filter_values.collect { |f| Va::SupervisorArcadeCondition.new(f.symbolize_keys, WorkspaceStrategies::Helpers::SupervisorRules.fetch('evaluate_on_type', f, MODULE_HASH[rule_type])) }
  end
  
  def filter_query
    query_strings = []
    params = []
    c_operator = (match_type.to_sym == :any ) ? ' or ' : ' and '
    supervisor_arcade_conditions.each do |c|
      if c.evaluate_on_type == MODULE_HASH[rule_type] && (Workspace.current.memoized_archived_ticket_fields[c.key].present? || Workspace.current.memoized_archived_ticket_fields_by_column_name[c.key].present?)
        next if match_type.to_sym == :any
        query_strings = []
        break
      end
      c_query = condition_query(c)
      unless c_query.blank?
        query_strings << c_query.shift
        params = params + c_query
      end
    end
    
    query_strings.empty? ? [] : ([ query_strings.join(c_operator) ] + params)
  end

  def get_joins(conditions, time_filter = nil)
    all_joins = [""]
    JOINS_HASH.each {|table,join| all_joins[0].concat(join) if conditions[0].include?(table.to_s) }
    (@based_on_bhrs && !all_joins[0].include?("helpdesk_ticket_states") && time_filter.present?) ? all_joins[0].concat(JOINS_HASH[:helpdesk_ticket_states]) : all_joins
  end

  # :nocov:
  def hide_password!
    return unless dispatchr_rule? || observer_rule? || api_webhook_rule?

    action_data.each do |action_data|
      action_data.symbolize_keys!
      if action_data[:name] == 'trigger_webhook' 
        action_data[:password] = '' and return
      end
    end
  end
  # :nocov:

  # :nocov:
  def set_encrypted_password
    return unless dispatchr_rule? || observer_rule? || api_webhook_rule?
    from_action_data, to_action_data = action_data_change
    webhook_action = nil

    
    to_action_data.each do |action_data|
      action_data.symbolize_keys!
      if action_data[:name] == 'trigger_webhook'
        return if action_data[:need_authentication].blank? || action_data[:api_key].present?
        if action_data[:password].blank? 
          webhook_action = action_data
        else
          action_data[:password] = encrypt(action_data[:password])
        end
        break
      end
    end

    unless (new_record? || webhook_action.nil?)
      from_action_data.each do |action_data|
        if action_data[:name] == 'trigger_webhook'
          webhook_action[:password] = action_data[:password]
          return true
        end
      end
    end
  end
  # :nocov:

  def clean_email_body
    action_data.each do |action_data|
      action_data = action_data.symbolize_keys
      if action_data.key?(:email_body)
        action_data[:email_body] = (email_body = Helpdesk::HtmlSanitizer.clean(action_data[:email_body])).is_a?(String) ?
                                      email_body.gsub('%7B','{').gsub('%7D','}') : email_body
      end
    end
  end

  def observer_rule?
    OBSERVER_RULES.include?(rule_type)
  end

  def api_webhook_rule?
    rule_type == API_WEBHOOK_RULE
  end

  def supervisor_rule?
    rule_type == SUPERVISOR_RULE
  end

  def dispatchr_rule?
    DISPATCHR_RULES.include?(rule_type)
  end

  def automation_rule?
    rule_type == SCENARIO_AUTOMATION
  end

  def name_unique_key_validate?
    (rule_type != SCENARIO_AUTOMATION && rule_type != SUPERVISOR_RULE)
  end

  # :nocov:
  def self.cascade_dispatchr_option
    CASCADE_DISPATCHR_DATA.map { |i| [I18n.t(i[1]), i[2]] }
  end

  def change_observer_rule?
    rule_type == CHANGE_OBSERVER_RULE
  end
  # :nocov:

  def set_action_change key,change
    @action_changes ||= {}
    @action_changes[key] ||= []
    if change.kind_of?(Array)
      @action_changes[key].concat(change)
    else
      @action_changes[key].push(change)
    end
  end

  def collect_action_changes(act_on,actions_performed)
    rule_hash = {
      id: id,
      name: name,
      changes: parse_system_changes(@action_changes, act_on, actions_performed)
    }
    rule_hash.merge!(workspace_id: workspace_id)
    {
      automation: {
        type: rule_type,
      },
      rule: rule_hash
    }
  end

  def based_on_bhrs
    val = filter_data.collect { |data| data[:based_on] }.compact
    @based_on_bhrs ||= val.present? ? SUP_EXEC_BASED_ON.invert[val.first.to_i] == :business_hrs && match_type == 'all' : false
  end

  def self.based_on
    [[I18n.t('admin.supervisor_rule.calendar_hour'), SUP_EXEC_BASED_ON[:calendar_hrs]], [I18n.t('admin.supervisor_rule.business_hour'), SUP_EXEC_BASED_ON[:business_hrs]]]
  end

  def filter_conditions(type = nil, custom_status_bhrs = false)
    sup_time_cond_fields ||= RuleEngine::VaConfig::FIELDS[:rule].select { |_key, value| value.in?(SUPERVISOR_TIME_FILTERS) }.keys
    filter_values = filter_array.select { |val| (type == :time_filters && sup_time_cond_fields.include?(val[:name].to_sym) || type == :non_time_filters && !sup_time_cond_fields.include?(val[:name].to_sym)) }
    if custom_status_bhrs
      filter_array.each do |filter|
        next unless filter[:name].eql?('hours_since_custom_status') && filter_values.select { |val| val[:value] == filter[:status_id] && val[:operator].eql?('is') }.blank?
        filter_values.push({ name: 'status', operator: 'is', value: filter[:status_id]})
      end
    end
    filter_values
  end

  private

  def condition_query(cond)
    case cond.evaluate_on_type
    when :ticket
      serialised_fields?(cond) ? cond.filter_json_query(@field.prefered_ff_col) : cond.filter_query
    else
      cond.filter_query
    end
  end

  def validate_add_note_action
    found = false
    action_data.each do |action|
      action[:name].eql?(ADD_COMMENT) || next
      if found
        errors.add(:base, I18n.t('errors.more_than_one_add_note'))
        return
      else
        found = true
      end
    end
  end

  def api_name_scoper
    VaRule.where(account_id: account_id, workspace_id: workspace_id, rule_type: rule_type)
  end

    # :nocov:
    def has_events?
      return unless observer_rule? || api_webhook_rule?
      errors.add(:base,I18n.t("errors.events_empty")) if(filter_data[:events].blank?)
    end
    # :nocov:

    def target
      @target ||= filter_data[:target]
    end
    
    def has_conditions?
      return unless supervisor_rule?
      errors.add(:base,I18n.t("errors.conditions_empty")) if(filter_data.blank?)
    end
    
    def has_actions?
      errors.add(:base,I18n.t("errors.actions_empty")) if(action_data.blank?)
    end

    def filter_array
      if observer_rule? || api_webhook_rule?
        filter_data[:conditions]
      elsif supervisor_rule?
        filter_data&.reject { |hsh| hsh[:based_on] }
      else
        filter_data
      end
    end

    def encrypt data
      public_key = OpenSSL::PKey::RSA.new(File.read("config/cert/public.pem"))
      Base64.encode64(public_key.public_encrypt(data))
    end

    def negatable_conditions
      conditions = []
      negatable_columns = RuleEngine::VaConfig.negatable_columns(account)
      actions.map do |act|
        if negatable_columns.include? act.action_key
          conditions << (Va::SupervisorArcadeCondition.new({ 
            :name => act.action_key, 
            :value => act.value, 
            :operator => RuleEngine::VaConfig::NEGATE_OPERATOR
          }, account))
        elsif ( act.action_key.eql?("set_nested_fields") && negatable_columns.include?(act.act_hash[:category_name]) )
          conditions << (Va::SupervisorArcadeCondition.new({ 
            :name => act.act_hash[:category_name], 
            :value => act.value, 
            :operator => RuleEngine::VaConfig::NEGATE_OPERATOR
          }, account))
          act.act_hash[:nested_rules].each do |field|
            conditions << (Va::SupervisorArcadeCondition.new({ 
              :name => field[:name], 
              :value => field[:value], 
              :operator => RuleEngine::VaConfig::NEGATE_OPERATOR
            }, account))
          end
        end
      end
      conditions
    end  

    def check_user_privilege
      return true unless automation_rule?
      actions.each do |action|
        if Va::ScenarioAutomationActions::ACTION_PRIVILEGE.key?(action.action_key.to_sym)
          return false unless
            User.current.privilege?(Va::ScenarioAutomationActions::ACTION_PRIVILEGE[action.action_key.to_sym])
        end
      end
      true
    end

    def config_module_type
      (rule_type == SUPERVISOR_RULE) ? :SupervisorRuleConfiguration : nil
    end

    def configuration_label
      name
    end

  def can_populate_configuration?
    super && (rule_type == SUPERVISOR_RULE)
  end

     # To make sure that condition operators are not being tampered.
     def has_safe_conditions?
       return true if filter_array.nil?
       filter_array.each do |filter|
         symbolized_filter = filter.symbolize_keys
         errors.add(:base, "Enter a valid condition") if symbolized_filter[:operator].present? && Va::Constants.operator_list[symbolized_filter[:operator].to_sym].nil?
       end
     end
end
