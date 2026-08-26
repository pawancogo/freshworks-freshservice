# frozen_string_literal: true
Rails.application.reloader.to_prepare do
RuleEngine::VaConfig.module_eval do
  class << self
    def custom_field_handler_type(field, handler_type, evaluate_on_type, rule)
      Rails.logger.info("Printing @evaluate_on_type. #{@evaluate_on_type.inspect} @rule: #{@rule.inspect}")
      Rails.logger.info("Printing evaluate_on_type. #{evaluate_on_type.inspect} rule: #{rule.inspect}")

      begin
        account = Account.current
        case evaluate_on_type
        when :ticket, :current_entity
          fetch_ticket_field field, account
        when :workspace
          client_field = account.workspace_form_from_cache.active_custom_fields.detect { |f| f.name == field }
          client_field.present? ? client_field.field_type : :default
        when :requester, :current_user, :user
          contact_field = account.contact_form.all_custom_contact_fields.detect { |cnf| cnf.name == field }
          contact_field.present? ? contact_field.field_type.to_sym : :default
        when :problem, :change, :release
          Rails.logger.info("Printing evaluate_on_type within :problem, :change, :release. #{@evaluate_on_type.inspect}")
          c_field = current_context.send("#{evaluate_on_type}_fields_from_cache").detect { |f| f.name == field || f.column_name == field }
          return c_field.field_type.to_sym if c_field && c_field.field_type
          return :default
        when :configitem
          Rails.logger.info("Printing @rule #{@rule.inspect}")
          (rule && rule.is_a?(Hash) && (rule[:field_type] != 'custom_lookup') && rule[:field_type].try(:to_sym)) || :default
        when :work_item
          return :work_item
        when :pull_request
          return :pull_request
        else
          Rails.logger.info("Printing @rule #{@rule.inspect}")
          (rule && rule.is_a?(Hash) && rule[:field_type].try(:to_sym)) || :default
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.info("Exception raised during fetching fields from cache. Exception Message: #{e&.message} - backtrace: #{e&.backtrace}")
        raise e
      end
    end

    def get_performer_list_by_value
      performer_enabled_config = {
        system_event: Account.current.er_system_events?
      }
      RuleEngine::Performer::PERFORMER_LIST_BY_VALUE.filter { |_, value| performer_enabled_config[value] != false }
    end

    def fetch_ticket_field(field, _account)
      ff = current_context.flexifields_with_ticket_fields_from_cache(exclude_archived: true).detect { |ff| ff.flexifield_name == field || ff.flexifield_alias == field }
      ticket_field = ff.present? ? ff.ticket_field : nil
      ticket_field = current_context.active_ticket_fields_from_cache.detect { |f| ((f.prefered_ff_col == field) || (f.name == field)) && !f.default } unless ticket_field.present?
      ticket_field.present? && ticket_field.parent_id.nil? ? ticket_field.field_type.to_sym : :default
    end

    def negatable_columns(account)
      custom_fields = account.active_ticket_fields.custom_and_non_filterable_fields.pluck(:name)
      custom_fields.push(RuleEngine::VaConfig::DEFAULT_NEGATABLE_COLUMS).flatten
    end

    def custom_handler(field, rule)
      return rule[:lhs_field_type].to_sym if rule[:lhs_field_type].present? # used to override default fields field_type
      return field if rule[:parent_type].blank?
      if %w[subflow input].include?(rule[:parent_type])
        subflow_field_handler(rule)
      elsif %w[reader].include?(rule[:parent_type])
        reader_field_handler(rule)
      else
        rule[:parent_type].to_sym
      end
    end

    def reader_field_handler(rule)
      Va::Constants::READER_HANDLER_BY_FIELD_TYPE[rule[:field_type]] || :reader
    end

    def subflow_field_handler(rule)
      Va::Constants::SUBFLOW_HANDLER_BY_FIELD_TYPE[rule[:field_type]] || rule[:parent_type].to_sym
    end

    private

    def current_context
      evaluate_on = Thread.current[:workspace_evaluate_on] if Thread.current[:workspace_evaluate_on]
      # need to cleanup this, after evaluating evaluate_on is present in all cases.
      evaluate_on.present? ? evaluate_on.workspace : Account.current
    end
  end
end
end
#Handler Related Code for Supervisor and Gamification
module Helpdesk::Initializers
  module RuleBoolean
    private

    def filter_query_selected
      [ "#{condition.db_column} = 1" ]
    end
    
    def filter_query_not_selected
      # null safe comparison
      [ "NOT #{condition.db_column} <=> 1" ]
    end

    def filter_query_negation
       value.to_bool ?  [ "#{condition.db_column} IS NOT TRUE "] : [ "#{condition.db_column} IS TRUE"]
    end

    def done(evaluate_on_value)
      selected(evaluate_on_value)
    end

    def not_done(evaluate_on_value)
      not_selected(evaluate_on_value)
    end
  end
  Rails.application.reloader.to_prepare do
  RuleEngine::Handlers::Rules::Boolean.send :include, RuleBoolean
  end
  module RuleEmail
    private

    def filter_query_is
      filter_query_contains
    end
    
    def filter_query_is_not
      filter_query_does_not_contain
    end
    
    def filter_query_contains
      [ "#{condition.db_column} like ?", "%#{value}%" ]
    end
    
    def filter_query_does_not_contain
      return [ "#{condition.db_column} not like ? and #{condition.db_column} is not ?", "%#{value}%",
        nil ] if condition.db_column =~ /to_emails/  # Fix for not like query (nil.to_yaml)
      
      [ "#{condition.db_column} not like ?", "%#{value}%" ]
    end
  end
  Rails.application.reloader.to_prepare do
  RuleEngine::Handlers::Rules::Email.send :include, RuleEmail
  end
  module RuleNumeric
    private

    def filter_query_is
      construct_query '='
    end
    
    def filter_query_is_not
      construct_query '!='
    end
    
    def filter_query_greater_than
      construct_query '>'
    end
    
    def filter_query_less_than
      construct_query '<'
    end

    def filter_query_includes
      ["#{condition.db_column} IN (?)", value]
    end

    def filter_query_does_not_include
      ["#{condition.db_column} NOT IN (?)", value]
    end
    
    def construct_query(q_operator)
      [ "#{condition.db_column} #{q_operator} ?", numeric_value ]
    end

    def filter_query_negation
      [ "#{condition.db_column} IS NULL OR #{condition.db_column} != ?", numeric_value ]
    end
  end
  Rails.application.reloader.to_prepare do
  RuleEngine::Handlers::Rules::Numeric.send :include, RuleNumeric
  end
  module RuleObjectId
    private

    def filter_query_is
      construct_query (proper_value ? '=' : 'is')
    end

    def filter_query_is_not
      construct_query (proper_value ? '!=' : 'is not')
    end

    def filter_query_includes
      return nil unless Account.current&.er_wf_group_filter_fix?

      return ["(#{condition.db_column} IS NULL OR #{condition.db_column} IN (?))", non_blank_values] if includes_null_value? && non_blank_values.present?
      return ["#{condition.db_column} IS NULL"] if includes_null_value?

      ["#{condition.db_column} IN (?)", non_blank_values]
    end

    def filter_query_does_not_include
      return nil unless Account.current&.er_wf_group_filter_fix?

      return ["(#{condition.db_column} IS NOT NULL AND #{condition.db_column} NOT IN (?))", non_blank_values] if includes_null_value? && non_blank_values.present?
      return ["#{condition.db_column} IS NOT NULL"] if includes_null_value?

      ["(#{condition.db_column} IS NULL OR #{condition.db_column} NOT IN (?))", non_blank_values]
    end

    #Checking 'proper_value' to avoid "column != null" condition as its invalid
    def filter_query_negation
      [ " #{condition.db_column} #{proper_value ? '!=' : 'is not'} ? OR #{condition.db_column} IS NULL ", proper_value ]
    end
    
    def construct_query(q_operator)
      [ "#{condition.db_column} #{q_operator} ?", proper_value ]
    end

    def includes_null_value?
      Array(value).include?('')
    end

    def non_blank_values
      Array(value).reject(&:blank?)
    end
  end
  Rails.application.reloader.to_prepare do
  RuleEngine::Handlers::Rules::ObjectId.send :include, RuleObjectId
  end
  module RuleText
    private

    def query_value
      value.empty? ? nil : value
    end

    def filter_query_is
      construct_query (query_value ? '=' : 'is')
    end
    
    def filter_query_is_not
      construct_query (query_value ? '!=' : 'is not')
    end

    def filter_json_query_is(key)
      construct_json_query key, (query_value ? '=' : 'is')
    end

    def filter_json_query_is_not(key)
      construct_json_query key, (query_value ? '!=' : 'is not')
    end

    def construct_query(query_operator)
     if query_operator.eql?('!='.freeze)
        [ "(#{condition.db_column} IS NULL OR #{condition.db_column} #{query_operator} ?)", query_value ]
      else
        [ "#{condition.db_column} #{query_operator} ?", query_value ]
      end
    end

    def construct_json_query(key, query_operator)
      if query_operator.eql?('!='.freeze)
        [ "(JSON_EXTRACT(#{condition.db_column},'$.#{key}') IS NULL OR JSON_EXTRACT(#{condition.db_column},'$.#{key}') #{query_operator} ?)", query_value ]
      else
        [ "JSON_EXTRACT(#{condition.db_column},'$.#{key}') #{query_operator} ?", query_value ]
      end
    end

    def filter_query_contains
      [ "#{condition.db_column} like ?", "%#{value}%" ]
    end
    
    def filter_query_does_not_contain
      # Fix for not like query to include nil
      [ "(#{condition.db_column} IS NULL OR #{condition.db_column} not like ?)", "%#{value}%"]
    end
    
    def filter_query_starts_with
      [ "#{condition.db_column} like ?", "#{value}%" ]
    end
    
    def filter_query_ends_with
      [ "#{condition.db_column} like ?", "%#{value}" ]
    end

    def filter_json_query_contains(key)
      [ "JSON_EXTRACT(#{condition.db_column},'$.#{key}') like ?", "%#{value}%" ]
    end
    
    def filter_json_query_does_not_contain(key)
      [ "(JSON_EXTRACT(#{condition.db_column},'$.#{key}') IS NULL OR JSON_EXTRACT(#{condition.db_column},'$.#{key}') not like ?)", "%#{value}%"]
    end
    
    def filter_json_query_starts_with(key)
      [ "JSON_UNQUOTE(JSON_EXTRACT(#{condition.db_column},'$.#{key}')) like ?", "#{value}%" ]
    end
    
    def filter_json_query_ends_with(key)
      [ "JSON_UNQUOTE(JSON_EXTRACT(#{condition.db_column},'$.#{key}')) like ?", "%#{value}" ]
    end

    def filter_query_negation(field_key=nil,field_values=nil)
      if field_key.nil?
        [ "#{condition.db_column} IS NULL OR #{condition.db_column} != ?", value ]
      else
        ["flexifields.#{FlexifieldDefEntry.ticket_db_column field_key} IS NULL OR flexifields.#{FlexifieldDefEntry.ticket_db_column field_key} != ?", field_value.to_s]
      end
    end

    def filter_json_query_negation(key)
      [ "JSON_EXTRACT(#{condition.db_column},'$.#{key}') IS NULL OR JSON_EXTRACT(#{condition.db_column},'$.#{key}') != ?", value ]
    end

  end
  Rails.application.reloader.to_prepare do
  RuleEngine::Handlers::Rules::Text.send :include, RuleText
  end

  module RuleTextArray
    private

    def filter_query_is
      construct_query('=', value)
    end
    
    def filter_query_is_not
      construct_query('!=', value)
    end
    
    def filter_query_contains
      construct_query('like', "%#{value}%")
    end
    
    def filter_query_does_not_contain
      construct_query('not like', "%#{value}%")
    end
    
    def filter_query_starts_with
      construct_query('like', "#{value}%")
    end
    
    def filter_query_ends_with
      construct_query('like', "%#{value}")
    end
    
    def construct_query(q_operator, q_value)
      columns = condition.db_column
      q_str = columns.collect { |db_column| "#{db_column} #{q_operator} ?" }.join(' or ')
      columns.size.times.collect { |n| q_value }.unshift("(#{q_str})")
    end
  end
  Rails.application.reloader.to_prepare do
  RuleEngine::Handlers::Rules::TextArray.send :include, RuleTextArray
  end
end

module Helpdesk::Initializers::RuleHandler

  def self.included(base)
    base.alias_method :evaluate_rule_without_itil, :evaluate_rule
    base.alias_method :evaluate_rule, :evaluate_rule_with_itil 

    base.alias_method :custom_evaluate_on_value_without_itil, :custom_evaluate_on_value
    base.alias_method :custom_evaluate_on_value, :custom_evaluate_on_value_with_itil

    base.alias_method :evaluate_getter_block?, :evaluate_getter_block_with_itil?
    base.alias_method :perform_hash_based_evaluation?, :perform_hash_based_evaluation_with_itil?
    base.safe_send :include, Concerns::WorkflowNodeLogging
    base.alias_attribute :configuration_label, :name
  end

  def filter_query
    begin
      send("filter_query_#{condition.operator}")
    rescue NoMethodError, ActiveRecord::RecordNotFound => e
      # todo: raise InvalidConfigException - FS-252838
      Rails.logger.info("Exception in filter_query - #{e.message}, for account_id #{Account.current.id}")
      return false if !respond_to?(condition.operator) || e.is_a?(ActiveRecord::RecordNotFound)
    end
  end

  def filter_json_query(key)
    send("filter_json_query_#{condition.operator}", key)
  end

  def evaluate_rule_with_itil(evaluate_on_value)
    #return evaluate_on_value.send(:casecmp, value)
    #making sure that condition.operator is not tampered, to prevent remote code execution security issue
    return false if condition.operator.nil? || Va::Constants.operator_list[condition.operator.to_sym].nil?
    begin
      log_condition_operands(evaluate_on_value)
      result = send(condition.operator, evaluate_on_value)
      condition_data = {
        lhs: condition.handler.rule_hash[:name],
        op: condition.handler.rule_hash[:operator],
        rhs: condition.handler.rule_hash[:value],
        val: evaluate_on_value,
        r: result
      }
      log_node_execution(node_type: :condition_entry, data: condition_data) if condition.handler.rule_hash.dig(:parent_value).blank?
      result
    rescue NoMethodError => e
      # todo: raise InvalidConfigException
      Rails.logger.info("condition operator was not found for #{condition.inspect}, for account_id #{Account.current.id}")
      return false unless respond_to?(condition.operator, evaluate_on_value)
    end
  end

  def log_condition_operands(evaluate_on_value)
    rule_hash = condition.handler.rule_hash
    lhs_info = "LHS: name: #{rule_hash[:name]}, operator: #{rule_hash[:operator]}, value: #{rule_hash[:value]}"
    rhs_value = rule_hash.dig(:parent_value).blank? ? evaluate_on_value : evaluation_value(evaluate_on_value)
    if rhs_value.is_a?(ActiveRecord::Associations::CollectionProxy)
      ids = rhs_value.klass&.column_names&.include?("item_id") ? rhs_value.pluck(:item_id) : rhs_value
      Rails.logger.info "#{lhs_info} ----- RHS: item_id value: #{ids}"
    else
      Rails.logger.info "#{lhs_info} ----- RHS: value: #{rhs_value}"
    end
  rescue => e
    Rails.logger.info "Error in log_condition_operands - #{e.message}, for account_id #{Account.current.id}"
    Rails.logger.info "Backtrace: #{e.backtrace.join("\n")}"
  end

  def custom_evaluate_on_value_with_itil(evaluate_on)
    return evaluate_on[@rule_hash[:getter]] unless %w[subflow input output reader expression].include?(@rule_hash[:parent_type])
    if %w[subflow input output].include?(@rule_hash[:parent_type])
      condition_value = evaluate_on.dig(@rule_hash[:evaluate_on], @rule_hash[:name])
      condition_value.is_a?(Hash) ? (condition_value.dig("id") || condition_value.dig("bo_display_id")) : condition_value
    else
      evaluate_on.dig(@rule_hash[:evaluate_on], @rule_hash[:name])
    end
  end

  def evaluate_getter_block_with_itil?(evaluate_on)
    # excluding archived ticket fields in automator execution.
    # Since getter key is used for other config types too, we are blacklisting (archived fields) here
    evaluate_on.is_a?(Helpdesk::Ticket) && (Workspace.current_workspace(evaluate_on.workspace_id).memoized_archived_ticket_fields.key?(rule_hash[:name].to_s) || Workspace.current_workspace(evaluate_on.workspace_id).memoized_archived_ticket_fields_by_column_name.key?(rule_hash[:name].to_s)) ? false : true
  end

  def perform_hash_based_evaluation_with_itil?(_evaluate_on)
    # used in lib/va/hash_based_condition_evaluator.rb
    condition.respond_to?(:hash_evaluator) && condition.hash_evaluator
  end
end
Rails.application.reloader.to_prepare do
RuleEngine::Handlers::RuleHandler.send :include, Helpdesk::Initializers::RuleHandler
end

module Helpdesk::Initializers::NestedCondition
  def self.included(base)
    base.alias_method :custom_eval_without_itil, :custom_eval
    base.alias_method :custom_eval, :custom_eval_with_itil

    base.alias_method :custom_condition_without_itil, :custom_condition
    base.alias_method :custom_condition, :custom_condition_with_itil

    base.safe_send :include, Workflow::FunctionalDataUtil
    base.safe_send :include, Workflow::Evaluators::Helpers
  end

  def custom_eval_with_itil(evaluate_on, key, context_key)
    # In MSP, we're introducing new client fields section
    # While configuring the condition_node > Client Fields: evaluate_on will save as 'workspace'.
    # In this case it should return the client object belongs to evaluate_on
    # Reason for placing this return at first place: In the condition match for "Task Parent return", we are returning the taskable for the "task" condition node. However, if the key is workspace, we need to return the client object instead.
    return Client.find_by(display_id: evaluate_on.workspace_id) if key.to_sym == :workspace && evaluate_on.respond_to?(:workspace_id)

    # Condition match for Task Parent
    return evaluate_on.taskable if :task != key && evaluate_on.is_a?(Itil::ItTask) && !Workflow::Constants::SPECIAL_NODES.include?(key)

    case key.to_sym
    when :ticket, :change, :problem
      RequestStore.store[:default_entity] || evaluate_on
    when :entity_to_move
      RequestStore.store[:entity_to_move]
    when :requester
      evaluate_on.requester
    when :current_user
      User.current
    when :requested_for
      evaluate_on.requested_for_user
    when :alert
      evaluate_on.primary_alert
    when :current_entity
      RequestStore.store[:current_entity]
    when :reader, :orchestration, :parser, :webrequest, :expression, :subflow, :input, :output
      retrieve_node_context(evaluate_on)
    when :loop_block
      context_data = retrieve_node_context(evaluate_on)
      iteration = evaluate_on.instance_variable_get(:@current_iteration).to_s
      data = context_data.dig(context_key, iteration)
      data
    else
      evaluate_on
    end
  end

  def custom_condition_with_itil(condition_list)
    condition_list[:getter] = condition_list[:parent_type] if %w(subflow input reader expression).include?(condition_list[:parent_type])
    condition_list
  end
end
Rails.application.reloader.to_prepare do
RuleEngine::NestedCondition.send :include, Helpdesk::Initializers::NestedCondition
end

module Helpdesk::Initializers::WorkflowEvent
  def self.included(base)
    base.safe_send :include, Va::FunctionalNode
    base.safe_send :include, Workflow::FunctionalDataUtil
    base.safe_send :include, Concerns::WorkflowNodeLogging
    base.safe_send :include, Workflow::Evaluators::Helpers

    base.alias_method :performer_without_itil, :performer
    base.alias_method :performer, :performer_with_itil

    base.alias_method :trigger_actions_without_itil, :trigger_actions
    base.alias_method :trigger_actions, :trigger_actions_with_itil

    base.alias_method :before_pass_through_without_itil, :before_pass_through
    base.alias_method :before_pass_through, :before_pass_through_with_itil

    base.alias_method :after_pass_through_without_itil, :after_pass_through
    base.alias_method :after_pass_through, :after_pass_through_with_itil

    base.alias_method :special_node_without_itil, :special_node
    base.alias_method :special_node, :special_node_with_itil

    base.alias_method :special_next_node_without_itil, :special_next_node
    base.alias_method :special_next_node, :special_next_node_with_itil

    base.alias_method :eval_node_without_itil, :eval_node
    base.alias_method :eval_node, :eval_node_with_itil

    base.alias_method :condition_pass_through_without_itil, :condition_pass_through
    base.alias_method :condition_pass_through, :condition_pass_through_with_itil

    base.alias_method :internal_matches_without_itil, :internal_matches
    base.alias_method :internal_matches, :internal_matches_with_itil

    base.alias_method :check_execution_limit_without_itil, :check_execution_limit
    base.alias_method :check_execution_limit, :check_execution_limit_with_itil

    base.alias_method :update_execution_count_without_itil, :update_execution_count
    base.alias_method :update_execution_count, :update_execution_count_with_itil

    base.alias_method :non_blocking_event_without_itil?, :non_blocking_event?
    base.alias_method :non_blocking_event?, :non_blocking_event_with_itil?

    base.alias_method :clear_current_event_without_itil?, :clear_current_event?
    base.alias_method :clear_current_event?, :clear_current_event_with_itil?

    base.class_eval do
      include Enrichment::ActivityServices::Helper
      include ::UtilityConcerns::CentralService
      include Itil::WorkflowEventCentralMethods
      include Itil::SaveModelChanges
      include Itil::WorkflowScheduleEventMethods
      include ::InstanceManagementConcerns::SandboxConcern
      belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
      central_publishable central_target: :workflow_event, blueprint: WorkflowEventsBlueprint
      before_save :set_workspace_id, if: -> { workspace_id.nil? }
      before_save :update_schedule
      before_destroy -> { remove_schedule(true) }
      before_destroy :handle_dependencies
      after_commit :workflow_activate_dependencies, on: [:create, :update], if: -> { !workflow.draft? && main_event? }
      handle_sandbox_operation parent_module: 'workflow/wf_base', parent_column: :workflow_id
      after_commit :update_dependency_im_configuration, on: %i(create update)
      delegate :deleted, to: :workflow
      attr_accessor :audit_prev_node_id, :approval_sets_resumption_status
    end
  end

  %w(position status).each do |attr|
    define_method("workflow_#{attr}") do
      self.workflow.try(attr)
    end
  end

  def update_dependency_im_configuration
    workflow.populate_configuration
  end
  
  def workflow_module
    self.workflow.try(:module_type)
  end

  def asset_type_id
    self.workflow.additional_config[:asset_type_id]
  end

  def task_parent_id
    workflow.additional_config[:task_parent_id]
  end

  def event_type
    additional_config&.[](:type)
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def set_workspace_id
    self.workspace_id = workflow.workspace_id
  end

   # Using the following Helpdesk::Initializers::WfBase::SPECIAL_NODES_VALUE.each do {} is resulting in
   # uninitialized constant Helpdesk::Initializers::WfBase (NameError) because Helpdesk::Initializers::WfBase is declared in rule_engine
   # after Helpdesk::Initializers::WorkflowEvent. Hence hardcoding here.
   %w(approval webrequest orchestration timer).each do |hidden_event_name, _|
    define_method "#{hidden_event_name}_event?" do
      additional_config&.dig(:type) == Helpdesk::Initializers::WfBase::SPECIAL_NODE_TYPES_BY_VALUE[hidden_event_name]
    end
  end

  def to_esv2_json
    additional_config = { 'configitem' => :asset_type_id, 'ittask' => :task_parent_id }
    included_attrs = [:id, :wf_node, :account_id]
    included_attrs << :workspace_id
    exec_method_names = [:filter_data, :workflow_position, :workflow_status, :workflow_module, :deleted].push(additional_config[workflow_module]).compact
    as_json(
      :root => false,
      :tailored_json => true,
      only: included_attrs ,
      methods: exec_method_names
    ).to_json
  end 

  ASSOC_MODULE_HASH = { associated_successor_tickets: :successor_tickets, associated_child_tickets: :minor_tickets, associated_tickets: :list_all_incidents, associated_problems: :list_problems, associated_changes: :list_changes }.freeze
  TASK_PARENT_MODULES = [:parent_ticket, :parent_problem, :parent_change, :parent_release]
  NESTED_EVENT_FIELD_TYPE = %w[default_category nested_field]

  def filter_data
    return [] if data.nil? || data[:events].nil?

    data[:events].each_with_object([]) do |event, filter_data|
      filter_data.concat([create_event_hash(event)])
      filter_data.concat(process_nested_events(event)) if NESTED_EVENT_FIELD_TYPE.include?(event[:field_type])
      filter_data
    end
  end

  def create_event_hash(event)
    event_hash = {event_name: event[:name]}
    event_hash.update({from: event[:from]}) if event.key?(:from)
    event_hash.update({to: event[:to]}) if event.key?(:to)
    if event.key?(:value)
      if event[:field_type].eql?('custom_checkbox'.freeze)
        event_hash[:to] = event[:value].to_bool
      else
        event_hash[:value] = event[:value]
      end
    end
    event_hash
  end

  def process_nested_events(event)
    event[:nested_rule].map do |nested_rule_event|
      create_event_hash(nested_rule_event)
    end
  end

  def check_execution_limit_with_itil(evaluate_on, log_activity = true)
    return false unless Account.current.system_trigger_workflow_enabled?
    node_type = node_type(@current_node).to_s
    return false unless node_type && [:action, :orchestration, :webrequest, :timer].include?(node_type.to_sym)
    execution_count = BaseRedis.get_key(Itil::RedisKeys::WF_EXECUTION_COUNT % {wf_process_id: Current.wf_process_id})&.to_i || 0
    limit_reached = execution_count >= workflow_execution_limit
    push_limit_reached_log(workflow_execution_limit, evaluate_on, node_type) if limit_reached && log_activity
    limit_reached
  end

  def push_limit_reached_log(workflow_execution_limit, evaluate_on, node_type)
    Rails.logger.info("Limit reached for account #{Account.current.id} - evaluate_on ID #{evaluate_on.id} - wf_process_id - #{Current.wf_process_id}")
    node = self.nodes.find_by(wf_node: @current_node.to_i)
    node_data = node[:data]
    output_meta = node_output_meta(node_type, 400, workflow_execution_limit)
    meta_data = node_meta_data(node_type, node, node_data, evaluate_on)
    FsLogger.workflow({node_type: node_type, current_node: @current_node.to_i, output_meta: output_meta, meta_data: meta_data}.to_json)
    push_log_to_central(node, evaluate_on, meta_data, node_type, output_meta)
    after_pass_through(evaluate_on)
  end
  
  def update_execution_count_with_itil
    return unless Current.wf_process_id.present?
    exec_key = Itil::RedisKeys::WF_EXECUTION_COUNT % {wf_process_id: Current.wf_process_id}
    BaseRedis.incr_key_with_expiry(exec_key)
  end

  def workflow_execution_limit
    @wf_exec_limit ||= BaseRedis.get_key(Itil::RedisKeys::WF_EXECUTION_LIMIT % {account_id: Account.current.id})&.to_i || Workflow::DEFAULT_EXECUTION_LIMIT
  end

  def condition_pass_through_with_itil(evaluate_on)
    @cnode = current_node_object
    Rails.logger.info "condition node not found for event #{id} & workflow #{workflow.id} - account #{Account.current.id}" if @cnode.nil?
    is_a_match = internal_matches(evaluate_on)
    Rails.logger.info "Condition #{@current_node.inspect} - match is #{is_a_match}"
    log_node_execution(node_type: :condition, evaluate_on: evaluate_on, workflow: workflow, wf_node: @current_node, data: { r: is_a_match, data: @cnode&.data&.keys&.first }, event_id: id)

    if @cnode.data.key?(:exp)
      @current_node = is_a_match.nil? ? nil : next_node(@current_node)[(is_a_match && 1) || 0]
    else
      @current_node = next_node(@current_node)[(is_a_match && 1) || 0]
    end
  end

  def internal_matches_with_itil(evaluate_on)
    if @cnode.data&.dig(:exp).present?
      is_a_match = eval_node(:expression, @cnode, evaluate_on)
    else
      resolve_rhs_placeholder_value(evaluate_on)
      is_a_match = @cnode.matches?(evaluate_on)
    end
    is_a_match
  end

  def resolve_rhs_placeholder_value(evaluate_on)
    condition_list = extract_condition_list(@cnode)
    condition_list.each do |condition|
      if resolvable?(condition[:rhs_parent_value], condition[:rhs_field_type])
        condition[:value] = resolve_placeholder_value(condition, evaluate_on)
      elsif condition[:name].eql?('associated_journey') && !Account.current.esm_workflow_journeyid_migration?
        resolve_journey_placeholder_value(condition)
      elsif condition[:name].eql?('requested_catalog_items')
        condition[:subconditions].each do |item_id, item_conditions|
          item_conditions.each do |subcondition|
            subcondition[:value] = resolve_placeholder_value(subcondition, evaluate_on) if resolvable?(subcondition[:rhs_parent_value], subcondition[:rhs_field_type])
          end
        end
      end
    end
  end

  def resolvable?(parent_value, field_type)
    parent_value.present? && (field_type == 'date' || field_type == 'date_time')
  end

  def extract_condition_list(condition_object)
    return if condition_object[:data].nil?
    condition_object[:data][:any] || condition_object[:data][:all]
  end

  def resolve_placeholder_value(condition, evaluate_on)
    result = decode_node(construct_decode_params(condition), evaluate_on)
    condition[:value] = parse_time_value(result[0][:value])
  end

  def resolve_journey_placeholder_value(condition)
    journey_ids = JourneyService::Utils.get_associated_journey_ids(condition[:value]).map(&:to_s)
    condition[:value] = condition[:value].is_a?(Array) ? journey_ids : journey_ids.first
  end

  def construct_decode_params(condition)
    params = { value: condition[:value], parent_value: condition[:rhs_parent_value] }
    if condition.key?(:sr_fields)
      params[:item_id] = condition[:rhs_item_id]
      params[:sr_fields] = condition[:sr_fields]
    end
    params[:parent_type] = condition[:rhs_parent_type] if condition.key?(:rhs_parent_type)
    params.with_indifferent_access
  end

  def search_alias_name
    "#{self.class.table_name}_#{self.account_id}"
  end

  def workflow_activate_dependencies
    return if workflow&.scheduled?
    event_uuid = generate_event_id
    Search::V2::Utils.enqueue_workflow_to_es(id, Account.current.id, "update", "#{event_uuid}-workflow_active_node_update")
    safe_send(:push_to_central_v2)
  end

  def workflow_deactivate_dependencies
    return if workflow&.scheduled?
    event_uuid = generate_event_id
    Search::V2::Utils.enqueue_workflow_to_es(id, Account.current.id, "destroy", "#{event_uuid}-workflow_active_node_deactivate")
    safe_send(:push_to_central_v2, collect_properties_v2.merge( { payload_type: 'workflow_active_node_deactivate', central_operation: 'destroy'}))
  end

  def handle_dependencies
    return if workflow&.scheduled?
    event_uuid = generate_event_id
    Search::V2::Utils.enqueue_workflow_to_es(id, Account.current.id, "destroy", "#{event_uuid}-workflow_active_node_destroy")
    safe_send(:push_to_central_v2, collect_properties_v2.merge( { payload_type: 'workflow_active_node_destroy', central_operation: 'destroy'}))
  end

  def before_pass_through_with_itil(evaluate_on)
    # clearing wf_event_id once an workflow resumes from an waiting event
    # In case of approval waiting event then it should it be either approved or rejected.
    if id == evaluate_on.wf_event_id && (!approval_event? || approved_or_rejected_event?(evaluate_on))
      Rails.logger.info "clearing wf_event_id | evaluate_on.wf_event_id: #{evaluate_on.wf_event_id} | id: #{id}"
      evaluate_on.wf_event_id = nil
    end
    # for approval and orchestration, previous visible event's job_id and context data form that event is loaded here
    if Account.current.er_wf_execution_job_id?
      if invisible?
        load_context_data(evaluate_on, workflow_id)
      else
        tracker = execution_job_tracker(evaluate_on, workflow_id)
        tracker.store_job_id
      end
    else
      @execution_job_id = load_job_id(evaluate_on, workflow_id)
      load_context_data(evaluate_on) if invisible?
    end
    @action_changes = {}
    @actions_performed = []
    log_event_begins(evaluate_on, workflow, wf_node, { te: @triggered_event, fl: flow }, event_id: id)
  end

  def approved_or_rejected_event?(evaluate_on)
    special_type = additional_config[:type]
    field = Workflow::WfBase::SPECIAL_NODE_TYPES_BY_FIELD_NAME[special_type]
    unless Workflow::WorkflowNode::HIDDEN_EVENT_NODES.include?(field.to_sym)
      value = get_approval_status(evaluate_on, field)
      Rails.logger.info "Approval event status: #{value} for workflow: #{workflow_id} for event: #{id}"
      return (field == :approval_status && value.in?(Itil::Approval::APPROVED_OR_REJECTED))
    end
    false
  end

  # cannot memoize as _object can be evaluate_on / target
  def track_changes?(_object)
    return (_object.taskable_type.eql?('Helpdesk::Ticket') || _object.taskable_type.eql?('Itil::Change') || _object.taskable_type.eql?('Itil::Problem')) if _object.is_a?(Itil::ItTask)
    (_object.is_a?(Helpdesk::Ticket) || _object.is_a?(Itil::Change) || _object.is_a?(Itil::Problem)) || _object.is_a?(Cmdb::ConfigItem)
  end

  def collect_task_changes(evaluate_on)
    # Task workflow specific actions
    task_action_changes = collect_action_changes(evaluate_on, @actions_performed, workflow, @action_changes, evaluate_on.workflow_owner) if @actions_performed.present? && track_changes?(evaluate_on)
    if @assoc_actions_performed.present?
      if track_changes?(evaluate_on.taskable)
        parent_changes = collect_action_changes(evaluate_on.taskable, @assoc_actions_performed, workflow,
                                                @assoc_action_changes, evaluate_on.workflow_owner, true)
        # Append update_task to Parent changes
        if task_action_changes.present?
          evaluate_on.system_changes = task_action_changes.deep_dup
          task_action_changes[:rule][:changes][:properties] = { title: evaluate_on.title, display_id: evaluate_on.human_display_id }
          parent_changes[:rule][:changes][:update_task] = task_action_changes[:rule][:changes]
          parent_changes[:rule][:properties] = task_action_changes[:rule][:properties]
        else
          evaluate_on.system_changes = parent_changes.deep_dup
        end
        evaluate_on.taskable_system_changes ||= []
        evaluate_on.taskable_system_changes << parent_changes
      end
      evaluate_on.taskable.save
    elsif task_action_changes.present?
      # Set update_task to Parent changes
      evaluate_on.system_changes = task_action_changes.deep_dup
      task_action_changes[:rule][:changes][:properties] = { title: evaluate_on.title, display_id: evaluate_on.human_display_id }
      task_action_changes[:rule][:changes] = { update_task:  task_action_changes[:rule][:changes] }
      evaluate_on.taskable_system_changes ||= []
      evaluate_on.taskable_system_changes << task_action_changes
    end
  end

  def after_pass_through_with_itil(evaluate_on)
    # this is to store/clear the context of workflow stuff like reader/orchestration context
    if @next_event && @next_event.invisible?
      # setting JOB ID when next node is the approval node.
      store_job_id_for_approval(evaluate_on) if @next_event.approval_event? && !Account.current.parallel_approvals?
      # resetting wf_event_id when orchestration ir approval sending failed, we can reuse this for other hidden nodes
      # and it will prevent from limbo cases
      evaluate_on.wf_event_id = nil if @action_failed && evaluate_on.wf_event_id.eql?(@next_event.id)
      store_context_data(evaluate_on, workflow_id)
    else
      clear_context_data(evaluate_on, workflow_id)
      BaseRedis.remove_key(Itil::RedisKeys::WF_EVENT_CONTEXT % {wf_jid: Current.wf_jid, workflow_id: workflow_id}) if Account.current.wf_seamless_exe?
    end
    evaluate_on.instance_variable_set(:@workflow_meta, {})
    # clearing JOB ID when approval event is the current node. 
    clear_job_id_for_approval(evaluate_on) if approval_event? && !Account.current.parallel_approvals?
    collect_task_changes(evaluate_on) and return if evaluate_on.is_a?(Itil::ItTask)
    # Workflow Summary Logs - Event Ends
    log_event_ends(evaluate_on, workflow, wf_node, event_id: id)

    if @actions_performed.present? && track_changes?(evaluate_on)
      evaluate_on.system_changes = collect_action_changes(evaluate_on, @actions_performed, self.workflow, 
        @action_changes, evaluate_on.workflow_owner)
    end
  end

  def store_job_id_for_approval(evaluate_on)
    BaseRedis.add_to_hash(Itil::RedisKeys::WF_APPROVAL_JOB_IDS % { account_id: Account.current.id }, "#{evaluate_on.display_id}_#{evaluate_on.wf_event_id}", Current.wf_jid) if Current.wf_jid.present?
  end

  def clear_job_id_for_approval(evaluate_on)
    BaseRedis.hdel(Itil::RedisKeys::WF_APPROVAL_JOB_IDS % { account_id: Account.current.id }, "#{evaluate_on.display_id}_#{id}")
  end

  def trigger_actions_with_itil(evaluate_on, doer=nil)
    action_object = self.nodes.actions.find_by(wf_node: @current_node.to_i)
    if action_object.blank?
      Rails.logger.info "action node not found for event - node #{wf_node} - event #{id} & workflow #{workflow.id} - account #{Account.current.id}"
      return
    end

    log_node_execution(node_type: :action, evaluate_on: evaluate_on, workflow: workflow, wf_node: @current_node, event_id: id)
    target = action_object.data[:target].to_sym
    track_changes = track_changes?(evaluate_on)
    associated_module = ASSOC_MODULE_HASH
    if associated_module.key?(target)
      target_objects = evaluate_on.safe_send(associated_module[target]).visible
      trigger_actions_on_associated_module(target_objects, doer, action_object.actions, @triggered_event, target, evaluate_on)
    elsif TASK_PARENT_MODULES.include?(target)
      # Task parent module actions
      target_objects = [evaluate_on.taskable]
      trigger_actions_on_associated_module(target_objects, doer, action_object.actions, @triggered_event, target, evaluate_on)
    else
      evaluate_on.skip_lifecycle_validation = true if evaluate_on.is_a?(Itil::Change)
      action_object.actions.each do |a|
        # if a has new format keys we need to decode the value, skip_action will be true when lego entity is not found
        a.act_hash, skip_action = decode_node(a.act_hash, evaluate_on)
        unless skip_action
          status = a.trigger(evaluate_on, doer, @triggered_event)
          log_node_execution(node_type: :action_entry, evaluate_on: evaluate_on, workflow: workflow, wf_node: @current_node, action: a&.action_key, event_id: id)

          @actions_performed.push(a.act_hash) if status && track_changes
          @action_changes.update(a.external_attr[:rule].instance_variable_get(:@action_changes) || {}) if track_changes
        else
          Rails.logger.info "INSIDE trigger_actions_with_itil action #{a.act_hash.inspect}, skipped this action as no lego record found matching this condition"
        end
      end
    end
  end  

  # need to update this space for change as well.
  def trigger_actions_on_associated_module(target_objects, doer, actions, triggered_event, target_module, evaluate_on = nil)
    if target_module.eql?(:associated_tickets)
      type = workflow.module_type.eql?('change') ? Va::Config::CHANGE_WORKFLOW : Va::Config::PROBLEM_WORKFLOW
    elsif target_module == :associated_child_tickets || target_module == :associated_successor_tickets
      type = Va::Config::TICKET_WORKFLOW
    elsif target_module.eql?(:associated_changes)
      type = Va::Config::RELEASE_WORKFLOW
    elsif TASK_PARENT_MODULES.include?(target_module)
      type = Va::Config::TASK_WORKFLOW
    elsif target_module.eql?(:associated_problems) && workflow.module_type.eql?(Va::Config::CHANGE_MODULE_TYPE)
      type = Va::Config::CHANGE_WORKFLOW
    end
    target_objects.each do |target|
      if Va::Config::TASK_WORKFLOW == type
        @assoc_action_changes ||= {}
        @assoc_actions_performed ||= []
        target.instance_variable_set(:@associated_evaluate_on, evaluate_on)
      elsif type
        @assoc_action_changes = {}
        @assoc_actions_performed = []
      end
      store_node_context_associated_module(target, evaluate_on)
      actions.each do |a| 
        # if a has new format keys we need to decode the value, skip_action will be true when lego entity is not found
        duplicate_act_hash = a.act_hash.deep_dup
        a.act_hash, skip_action = decode_node(a.act_hash, target)
        unless skip_action
          a.external_attr[:rule].instance_variable_set(:@action_changes, {}) unless type == Va::Config::TASK_WORKFLOW
          status = a.trigger(target, doer, triggered_event)
          @assoc_actions_performed.push(a.act_hash) if status and type
          @assoc_action_changes.update(a.external_attr[:rule].instance_variable_get(:@action_changes) || {}) if type
        else
          Rails.logger.info "INSIDE trigger_actions_with_itil action #{a.act_hash.inspect}, skipped this action as no lego record found matching this condition"
        end
        a.act_hash = duplicate_act_hash
      end
      target.changed_by_observer = true
      target.skip_lifecycle_validation = true if target.is_a?(Itil::Change)
      if type && type != Va::Config::TASK_WORKFLOW && track_changes?(target) && !@assoc_actions_performed.empty?
        target.system_changes = collect_action_changes(target, @assoc_actions_performed, self.workflow, 
          @assoc_action_changes, type, true)
      end
      target.save unless type == Va::Config::TASK_WORKFLOW
      sleep 1
    end
  end

  def set_action_change key,change
    @action_changes ||= {}
    @action_changes[key] ||= []
    if change.kind_of?(Array)
      @action_changes[key].concat(change)
    else
      @action_changes[key].push(change)
    end
  end

  # there are instances where actions_performed is false but we want to log the activities for failures nontheless
  # so that (@actions_performed.present? && track_changes?(evaluate_on)) works in after_pass_through_with_itil.
  def failed_actions_performed(actions_performed)
    @actions_performed.push(actions_performed)
  end

  def collect_action_changes(act_on, actions_performed, workflow, action_changes, type, assoc_activity = false)
    hsh = {
      automation: {
        type: type,
      },
      rule: {
        id: workflow.id,
        name: workflow.transformed_name,
        workspace_id: workflow.workspace_id,
        properties: {
          current_event_name: self.label
        },
        changes: parse_system_changes(action_changes, act_on, actions_performed)
      }
    }
    hsh[:rule][:properties].update(waiting_event_names(act_on, workflow)) unless assoc_activity
    hsh
  end

  def waiting_event_names(act_on, workflow)
    event_id = @next_event&.id
    hsh = {}
    unless event_id.blank?
      label = workflow.events.find(event_id).try(:label)
      hsh.update({ waiting_event_names: [label] })
    end
    hsh
  end

  def special_node_with_itil
    invisible?
  end

  def special_next_node_with_itil(evaluate_on)
    # special event will have additional_config with two key value pairs. "type" indicating special event type e.g "approval_status" and "visible" - 0 indicating invisible.
    # In special event's flow, next node of event will be two or more key value pairs - indicating approval / rejection / other flows. 
    # Based on evaluate_on's "approval_status" (special event type in this case), next node will be chosen 
    hsh = self.flow[self.wf_node]
    special_type = self.additional_config[:type]
    field = Workflow::WfBase::SPECIAL_NODE_TYPES_BY_FIELD_NAME[special_type]
    if Workflow::WorkflowNode::HIDDEN_EVENT_NODES.include?(field.to_sym)
      next_node = hsh
    else
      value = get_approval_status(evaluate_on, field)
      return if field == :approval_status && !value.in?(Itil::Approval::APPROVED_OR_REJECTED)
    end
    next_node = hsh[value.to_i] unless value.nil?
    evaluate_on.wf_event_id = nil if next_node.nil? && !non_blocking_event?
    next_node
  end

  def get_approval_status(evaluate_on, field)
    Account.current.parallel_approvals? ? get_approval_sets_resumption_status(evaluate_on) : evaluate_on.safe_send("#{field}")
  end

  def get_approval_sets_resumption_status(evaluate_on)
    # In the context of parallel approvals, when workflow resumes from approval event, then approval_sets_resumption_status will be set
    # But adding the following check to ensure, workflow is halted.
    if approval_sets_resumption_status.nil?
      Rails.logger.error("approval_sets_resumption_status is nil for account_id: #{Account.current.id} wf_jid: #{Current.wf_jid} entity: #{evaluate_on.id}")
      return ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:requested]
    end
    approval_sets_resumption_status
  end

  def invisible?
    self.additional_config.present? && self.additional_config[:visible] == 0
  end

  def validate_events?(doer, evaluate_on, current_events)
    if data.key?(:performer)
      unless performer.matches? doer, evaluate_on
        Rails.logger.info("performer validation didnt match. evaluate_on_id: #{evaluate_on.id} doer: #{doer.inspect} account_id: #{Account.current.id}, event: #{id} workflow_id: #{workflow_id}")
        return false
      end
    end
    event_matches? current_events, evaluate_on
  end

  private
  def performer_with_itil
    @performer ||= Va::Performer.new(data[:performer].symbolize_keys)
  end

  def clear_current_event_with_itil?(evaluate_on, event_context = self)
    @current_node.nil? && !non_blocking_event?(event_context, evaluate_on) && evaluate_on.wf_event_id.eql?(event_context.id)
  end

  # this method is used in workflow gem and will be used for parser webrequest and orch node is future
  def non_blocking_event_with_itil?(event_context = self, evaluate_on = nil)
    # @next_event is set in pass_through method in workflow gem
    return true if event_context.approval_event? && evaluate_on&.non_blocking_approval_enabled? && Account.current.parallel_approvals?
    approval_type = event_context.approval_event? && evaluate_on.is_a?(Helpdesk::Ticket) && evaluate_on.incident?
    Workflow::WfBase::SPECIAL_NODE_TYPES_BY_VALUE.reject { |k, _v| k == 'approval' }.value?(event_context.event_type) || approval_type
  end
end
Rails.application.reloader.to_prepare do
Workflow::WorkflowEvent.send :include, Helpdesk::Initializers::WorkflowEvent
end

module Helpdesk::Initializers::WfBase

  SPECIAL_NODE_TYPES = [
    [ 1, 'approval'.freeze,          :approval_status],
    [ 2, 'orchestration'.freeze, :orchestration],
    [ 3, 'webrequest'.freeze,  :webrequest],
    [ 4, 'timer'.freeze, :timer]
  ]

  MAX_ACTIVE_SCHEDULED_WORKFLOWS = 200

  SPECIAL_NODE_TYPES_BY_KEY = Hash[SPECIAL_NODE_TYPES.map { |i| [i[0], i[1]] }]
  SPECIAL_NODE_TYPES_BY_VALUE = Hash[SPECIAL_NODE_TYPES.map { |i| [i[1], i[0]] }]
  SPECIAL_NODE_TYPES_BY_FIELD_NAME = Hash[SPECIAL_NODE_TYPES.map { |i| [i[0], i[2]] }]
  #Adding this two constants here since we are using this in workflowTriggerContext middleware client and server
  SYSTEM_TRIGGER_WORKERS = ["Ticket::UpdateTicketStatesSidekiq"]
  WORKFLOW_QUEUES = %w(workflow workflow_paid workflow_premium workflow_trial workflow_free)

  def self.included(base)
    base.class_eval do
      include Itil::SaveModelChanges
      include ::UtilityConcerns::CentralService
      include Itil::WorkflowCentralChanges
      include Workspace::ModelMethods
      include ::InstanceManagementConcerns::SandboxConcern
      include ::InstanceManagementConcerns::ApiNameGenerator
      include ::InstanceManagement::ConfigurationConcern
      include Admin::WorkflowsHelper
      include Workflow::ApprovalSetsHelper
      belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
      belongs_to :parent, class_name: 'Workflow::WfBase', primary_key: :id, foreign_key: :parent_id

      has_one :child_workflow, -> { exclude_deleted }, class_name: 'Workflow::WfBase', primary_key: :id, foreign_key: :parent_id
      scope :exclude_child_workflows, -> do
        draft_archive_state = [Workflow::STATES[:draft], Workflow::STATES[:archive]].join(',')
        where("(parent_id is NULL AND status = #{Workflow::STATES[:draft]}) OR status NOT IN (#{draft_archive_state})")
      end
      scope :exclude_deleted, -> { where(deleted: false) }
      scope :exclude_loop_workflows, -> { where("workflow_type != #{Workflow::TYPES[:loop_block]} OR workflow_type IS NULL") }
      scope :deleted_workflows, -> { where(deleted: true) }

      validate :name_taken?
      validate :max_active_scheduled_workflows
      validate :validate_subflow_count, on: :create, if: -> { Account.current.er_subflows? }
      before_save :on_status_change
      after_commit :publish_subflow_dependencies, on: [:create, :update], if: -> { Account.current.er_subflows? && workflow_type == Workflow::TYPES[:subflow] }
      after_commit :update_loop_workflow_status, on: [:create, :update], if: -> { Account.current.er_wf_loop_node? && ![Workflow::TYPES[:subflow], Workflow::TYPES[:loop_block]].include?(workflow_type) && previous_changes[:deleted].blank? }
      after_commit :update_schedule
      after_commit :update_dependencies, on: [:create, :update]
      after_commit :calc_workflow_api_v1_redis, on: :update, if: :can_calc_workflow_api_v1_redis?
      after_commit :remove_wf_from_api_v1_redis, on: :update, if: :can_remove_archive_wf_from_api_v1_redis?
      after_commit :update_parent_dependency
      after_commit :enqueue_workflow_validation, on: [:create, :update]
      after_update :handle_soft_deletion, if: -> { previous_changes[:deleted].present? && deleted? }
      after_update :handle_soft_delete_for_dependent_loops, if: -> { Account.current.er_wf_loop_node? && previous_changes[:deleted].present? }
      after_commit :handle_soft_delete_for_dependent_loops, if: -> { Account.current.er_wf_loop_node? && instance_variable_get(:@update_loop_properties) }
      after_destroy :remove_wf_from_api_v1_redis, if: :can_remove_wf_from_api_v1_redis?
      before_destroy :collect_and_clear_events, if: -> { Account.current.er_subflows? && !deleted? && active? }
      alias_attribute :configuration_label, :name
      alias_attribute :updated_by, :last_updated_user_id
      populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

      attr_accessor :highlight_description, :highlight_name
      handle_sandbox_operation
      central_publishable central_target: :workflow, blueprint: WorkflowBlueprint
      validates_uniqueness_to_tenant :name, case_sensitive: false, scope: [:module_id, :status, :workspace_id, :deleted], unless: :can_validate_name?
      # can_validate_name behaves like a switch for choosing between 
      # validates_uniqueness_to_tenant in rule_engine or wf_base in workflow gem
      # validates_uniqueness_to_tenant in rule_engine will be considered
      # Kindly go through the code in workflow gem too
      def can_validate_name?
        false
      end

      Workflow::WF_MODULES_LIST.keys.each do |module_name|
        define_method("#{module_name}?") do
          Workflow::WF_MODULES_LIST[module_name] == module_id
        end
      end

      def publish_subflow_dependencies
        return if parent_id.nil?
        return unless previous_changes.key?(:status) && previous_changes[:status][1] == Workflow::STATES[:active]
        enque_worker_for_dependent_workflows(id, parent_id)
      end

      def update_loop_workflow_status
        return unless previous_changes.key?(:status)
        loop_wf_ids = Workflow::WorkflowNode.where(workflow_id: id).loops
                                           .joins(:node_mapping)
                                           .pluck('workflow_node_mappings.subflow_id')
                                           .compact
        return if loop_wf_ids.blank?

        Account.current.workflows.where(id: loop_wf_ids).where.not(status: status).update_all_in_batches(status: status)
      end

      def on_status_change
        return if changes['status'].blank? || User.current.blank?

        case status
        when Workflow::STATES[:active]
          self.activated_by = User.current.id
          self.activated_at = Time.zone.now
        when Workflow::STATES[:inactive]
          self.deactivated_by = User.current.id
          self.deactivated_at = Time.zone.now
        end
      end

      def task_parent
        Va::TaskWfAutomationDefinition::TASK_PARENT.fetch(additional_config[:task_parent_id], nil)
      end

      def v1_api?
        additional_config[:has_v1_api]
      end

      def asset_type
        asset_type_id = additional_config[:asset_type_id]
        asset_type_name = (Admin::WorkflowsHelper::ALL_ASSETS_ID == asset_type_id) ? I18n.t('cmdb.items.filters.default.all_assets') : load_asset_types[asset_type_id]
        { id: asset_type_id, name: asset_type_name }
      end

      def wf_api_v1_redis_key
        Redis::RedisKeys::API_V1_WF_IDS % { account_id: Account.current.id }
      end

      def calc_workflow_api_v1_redis
        new_wf_ids = Account.current.all_workflows.where("additional_config LIKE ? ", "%has_v1_api%").limit(20).ids
        new_wf_ids.empty? ? BaseRedis.remove_key(wf_api_v1_redis_key) : BaseRedis.sadd(wf_api_v1_redis_key, new_wf_ids)
      end

      def remove_wf_from_api_v1_redis
        BaseRedis.srem(wf_api_v1_redis_key, self.id)
        calc_workflow_api_v1_redis if BaseRedis.smembers(wf_api_v1_redis_key).empty?
      end

      def warned_api_v1_account?
        Account.current.api_v1_deprecated_wf_feature? && !Account.current.api_v1_restricted?
      end

      def can_remove_wf_from_api_v1_redis?
        warned_api_v1_account? && BaseRedis.sismember?(wf_api_v1_redis_key, self.id)
      end

      def can_calc_workflow_api_v1_redis?
        warned_api_v1_account? && BaseRedis.smembers(wf_api_v1_redis_key).empty?
      end

      def can_remove_archive_wf_from_api_v1_redis?
        self.archive? && can_remove_wf_from_api_v1_redis?
      end

      def validate_subflow_count
        return true unless subflow? && parent_id.nil?
        subflows_count = get_subflows_count_based_on_workspace(self)
        errors.add(:base, I18n.t('flash.workflow.maximum_subflows_reached_for_workspace')) if subflows_count >= Workflow::MAXIMUM_SUBFLOWS_COUNT_PER_WORKSPACE
      end

      def api_name_scoper
        Account.current.workflows.where(workspace_id: workspace_id, module_id: module_id)
      end

      def subflow?
        workflow_type == Workflow::TYPES[:subflow]
      end
    end

    def child?
      self.parent_id && self.draft?
    end

    def transformed_name
      self.archive? ? "#{self.name.split(" - ")[0..-2].join} (Archived)": self.name
    end

    def scheduled?
      Workflow::TYPES[:scheduled].cover?(workflow_type)
    end

    def subflow?
      Workflow::TYPES[:subflow] == workflow_type
    end

    def loop_block?
      Workflow::TYPES[:loop_block] == workflow_type
    end

    def update_schedule
      return true unless main_event.present? && @model_changes.key?(:status)

      result = active? ? main_event.add_kairos_schedule : main_event.remove_kairos_schedule
      unless result
        errors.add(:base, 'kairos_request_failed')
        throw(:abort)
      end
      result
    end

    def name_taken?
      return unless changes.key?('name')
      workflow = fetch_matched_workflow
      errors.add(:name, :taken) if workflow.present?
    end

    def fetch_matched_workflow
      if scheduled?
        scope = :all_scheduled_workflows
      elsif Account.current.er_subflows? && subflow?
        scope = :all_subflows
      else
        scope = :all_event_workflows
      end
      ids = parent_id.present? ? [nil, parent_id, id] : [nil, id]
      current_context = Workspace.current.global_workspace? ? Account.current : Workspace.current
      exclude_draft = instance_variable_get(:@exclude_draft) || false
      if Account.current.er_subflows? && exclude_draft
        # draft workflow should also be checked since during subflow publish, we will be creating a cloned workflow while for source workflow, draft workflow can be present as well which will return name_taken as true
        return current_context.all_workflows.safe_send(scope).where(module_id: module_id, name: name).where.not(id: ids).where.not(status: [Workflow::STATES[:archive], Workflow::STATES[:draft]])
      end
      current_context.all_workflows.safe_send(scope).where(module_id: module_id, name: name).where.not(id: ids).where.not(status: Workflow::STATES[:archive])
    end

    def delete_configuration?
      archive?
    end

    def populate_configuration?
      active? || inactive? || (draft? && parent_id.blank?)
    end

    def config_module_name
      workflow_type = Workflow::WF_MODULES_LIST_INVERTED[module_id].capitalize
      workflow_type = 'Asset' if module_id == 5 # Asset module
      if scheduled?
        :"#{workflow_type}ScheduleWorkflow"
      elsif subflow? || loop_block?
        :"#{workflow_type}Subflow"
      else
       :"#{workflow_type}EventWorkflow"
      end
    end

    def config_module_type
      "#{config_module_name}Configuration".to_sym
    end

    def update_dependencies
      return if workflow_type.eql?(Workflow::TYPES[:subflow])
      main_event.workflow_activate_dependencies if (@model_changes.include?(:status) || @model_changes.include?(:position)) && active?
      main_event.workflow_deactivate_dependencies if (@model_changes.include?(:status) && !active?) && !draft? && main_event
    end

    def update_parent_dependency
      return unless draft?
      parent&.populate_configuration
    end

    def max_active_scheduled_workflows
      errors.add(:base, I18n.t('js_translations.business_rules.validation_error.max_limit', num: MAX_ACTIVE_SCHEDULED_WORKFLOWS, type: I18n.t('en.admin.workflow.sidebar.scheduled_workflow') )) if Workspace.current&.workflows&.all_scheduled_workflows&.active&.size.to_i > MAX_ACTIVE_SCHEDULED_WORKFLOWS;
    end

    def handle_soft_delete_for_dependent_loops
      nodes.loops.joins(:node_mapping).includes(node_mapping: :workflow).find_each do |loop_node|
        loop_node.node_mapping.workflow.update(deleted: deleted, status: status)
      end
    end

    def handle_soft_deletion
      child_workflow.update({ parent_id: nil }) if child_workflow.present?
      clear_events
    end

    def enqueue_workflow_validation
      return if subflow? || loop_block?

      SidekiqWorker.enqueue(
        Workflow::ValidationWorker,
        {
          workflow_id: id,
          parent_workflow_id: nil
        }
      )
    end

    def collect_and_clear_events
      approval_event_ids, non_approval_event_ids = collect_events
      return if approval_event_ids.empty? && non_approval_event_ids.empty?
      event_ids_to_clear = approval_event_ids + non_approval_event_ids
      if Account.current.parallel_approvals?
        event_ids_to_clear = non_approval_event_ids
        unless approval_event_ids.empty?
          params = { filter_attributes: { wf_event_id: approval_event_ids }, values_to_update: { wf_event_id: nil, wf_jid: nil } }
          clear_wf_event_from_approval_sets(params)
        end
      end
      SidekiqWorker.enqueue(DetachWorkflow, { event_ids: event_ids_to_clear, account_id: account_id, module_type: Workflow::WF_MODULES_LIST_INVERTED[module_id], acts_as_tenant: :true })
    end

    def clear_events
      SidekiqWorker.enqueue(Workflow::ClearSubflowApprovals, { workflow_id: id, acts_as_tenant: :true }) if Account.current.er_subflows? && Account.current.parallel_approvals? && !subflow? && nodes.subflows.exists?
      return unless status_previously_changed? && inactive? && events.present?
      collect_and_clear_events
    end

    def collect_events
      approval_event_ids = []
      non_approval_event_ids = []
      events.find_each(batch_size: 100) do |event|
        if event.approval_event?
          approval_event_ids << event.id
        else
          non_approval_event_ids << event.id
        end
      end
      [approval_event_ids, non_approval_event_ids]
    end
  end
end
Rails.application.reloader.to_prepare do
Workflow::WfBase.send :include, Helpdesk::Initializers::WfBase
end

module Helpdesk::Initializers::WorkflowNode
  def self.included(base)
    base.class_eval do
      include ::UtilityConcerns::CentralService
      include Itil::WorkflowActionCentralMethods
      include Itil::WorkflowConditionCentralMethods
      include Itil::WorkflowParserCentralMethods
      include Itil::WorkflowWebrequestCentralMethods
      include Itil::WorkflowSubflowCentralMethods
      include Itil::WorkflowTimerCentralMethods
      include Itil::WorkflowExpressionCentralMethods
      include Workflow::Scheduled::ConditionBuilderMethods
      include Itil::WorkflowOrchestrationCentralMethods
      include Itil::WorkflowReaderCentralMethods
      include Itil::WorkflowLoopBlockCentralMethods
      include ::InstanceManagementConcerns::SandboxConcern
      handle_sandbox_operation parent_module: 'workflow/workflow_event', parent_column: :wf_event_id
      belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
      before_destroy :clear_loop_dependencies, if: -> { Account.current.er_wf_loop_node? && node_type(wf_node).eql?(:loop_block) }
      central_publishable central_target: :workflow_node, blueprint: WorkflowNodesBlueprint
      before_save :validate_node_data
      before_save :set_workflow_id, if: -> { workflow_id.nil? }
      after_commit :update_dependency_im_configuration, on: %i(create update)
    end
  end

  # rubocop:disable all
  def workspace
    workflow.workspace
  end
  # rubocop:enable all

  def set_workflow_id
    # setting workflow_id for cloned workflows here since workflow_id is not updated in nodes by default during cloned_workflow save
    if event
      self.workflow_id = event.workflow_id
    elsif Account.current.er_subflows? && subflow_def
      self.workflow_id = subflow_def.workflow_id
    else
      error_object = WorkflowNodes::Errors::InvalidDataError.new('WORKFLOW_ID_CANNOT_BE_EMPTY')
      raise error_object
    end
  end

  def validate_node_data
    node_type = node_type(wf_node)
    return unless node_type == :action || (node_type.eql?(:subflow) && Account.current.er_subflows?)
    object = Object.const_get("WorkflowNodes::#{node_type.capitalize}::#{node_type.capitalize}Validator").new(data)
    object.validate
  end

  def update_dependency_im_configuration
    return workflow.populate_configuration if Account.current.er_subflows?
    event.workflow.populate_configuration
  end

  def clear_loop_dependencies
    dependent_workflow = node_mapping&.workflow
    return if dependent_workflow.nil?

    dependent_workflow.nodes.each do |node|
      # Setting parent workflow here since for nodes inside loop block, audit will happen after commit
      # and at that time parent workflow will not be accessible from node_mapping.workflow
      node.instance_variable_set(:@audit_node_delete, true)
      node.instance_variable_set(:@parent_workflow, workflow)
      node.instance_variable_set(:@workflow, dependent_workflow)
      node.instance_variable_set(:@audit_prev_next_disabled, true)
      node.workflow = workflow
      node.destroy
    end
    dependent_workflow.subflow_defs.destroy_all
    dependent_workflow.events.destroy_all
    dependent_workflow.destroy
  end
end
Rails.application.reloader.to_prepare do
Workflow::WorkflowNode::HIDDEN_EVENT_NODES = %I(orchestration webrequest timer)
Workflow::WorkflowNode.send :include, Helpdesk::Initializers::WorkflowNode
end

module Helpdesk
  module Initializers
    # rubocop:disable all
    module SubflowDef
      def self.included(base)
        base.class_eval do
          include Itil::SaveModelChanges
          include ::UtilityConcerns::CentralService
          include Itil::SubflowDefCentralMethods
          include Workflow::CommonMethods::Base
          include Va::FunctionalNode
          include Workflow::FunctionalDataUtil
          include Concerns::WorkflowNodeLogging
          include Workflow::Evaluators::Helpers

          delegate :workspace_id, to: :workflow

          before_save :validate_subflow_def_data, if: -> { Workflow::SubflowDef::TYPES[:subflow] == wf_node }
          central_publishable central_target: :subflow_def, blueprint: SubflowDefBlueprint
          attr_accessor :audit_prev_node_id, :approval_sets_resumption_status
        end
      end

      def validate_subflow_def_data
        validator = ::SubflowDef::Validator.new(input_data, output_data)
        unless validator.validate
          error_object = ::SubflowDef::Errors::InvalidDataError.new(validator.errors.messages)
          raise error_object
        end
        true
      end

      def invisible?
        false
      end

      def label
        ""
      end
    end
    # rubocop:enable all
  end
end
Rails.application.reloader.to_prepare do
Workflow::SubflowDef.send :include, Helpdesk::Initializers::SubflowDef

RuleEngine::Handlers::Rules::Text.module_eval do
  def contains(evaluate_on_value)
    eval_val = evaluation_value(evaluate_on_value)
    eval_val && eval_val.downcase.include?(value.downcase)
  end
end
end
