# frozen_string_literal: true
module Sandbox::WfCopyableListsHelper
  include Sandbox::Constants

  USER_FS_OBJECTS = %w[requesters agents].freeze

  def wf_copyable_meta
    @copyable_lists_from_nodes ||= begin
      @copyable_lists = {
        req_group_list: [],
        users_list: [],
        tags_list: [],
        asset_list: []
      }
      Sharding.run_on_replica do
        ActsAsTenant.with_tenant(Account.current) do
          Account.current.all_workflows.each do |workflow|
            @workflow_context = workflow
            condition_node
            action_node
            reader_node
            event_node
            subflow_def_node
            subflow_node
          end
          supervisor_rule_copyable_meta
        end
        br_copyable_meta
      end
      @copyable_lists.each do |_key, value|
        value.uniq!
        value.flatten!
        value.compact!
      end
      @copyable_lists
    end
  end

  private

  def supervisor_rule_copyable_meta

    return unless Account.current.instance_management_feature_enabled?
    VaRule.where(account_id: Account.current.id, rule_type: Va::Config::SUPERVISOR_RULE).each do |rule|
      rule.filter_data.each do |filter|
        supervisor_filter_meta_data(filter)
      end
      rule.action_data.each do |action|
        supervisor_action_meta_data(action)
      end
    end
  end

  def supervisor_filter_meta_data(filter)
    if Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(filter[:field_type])
      copy_lookup_field_meta(filter, :ticket)
    elsif filter[:name].eql?('responder_id')
      copy_user_list(filter)
    end
  end

  def supervisor_action_meta_data(action)
    if action[:name].in?(%w(send_email_to_agent send_email_to_requester))
      copy_user_list(action, :email_from)
      copy_user_list(action, :email_to)
    elsif action[:name].eql?('send_email_to_group')
      copy_user_list(action, :email_from)
    elsif action[:name].eql?('add_task')
      copy_user_list(action, :assign_to)
    elsif Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(action[:field_type])
      copy_lookup_field_meta(action, :ticket)
    elsif action[:name].eql?('add_watcher')
      copy_user_list(action)
    end
  end

  def copy_lookup_field_meta(meta_data, module_type)
    copy_user_list(meta_data) if user_lookup_data_source?(meta_data[:name], module_type)
    copy_asset_list(meta_data) if asset_lookup_data_source?(meta_data[:name], module_type)
  end

  def copy_user_list(meta, attr = :value)
    return if meta[attr].blank?

    copyable_data(:users_list, meta[attr])
  end

  def copy_asset_list(meta, attr = :value)
    return if meta[attr].blank?

    copyable_data(:asset_list, meta[attr])
  end

  def condition_node
    workflow_nodes(:condition).find_each(batch_size: 300) do |node|
      @node_context = node
      next unless Regexp.new(CONDITION_NODE_LIST.join('|')).match(node.data.to_s)
      node_context_data.each do |condition|
        module_type = condition[:evaluate_on]
        copyable_data(:users_list, condition[:value]) if COPYABLE_USER_MODULES.include?(condition[:name]) || (Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(condition[:field_type]) && user_lookup_data_source?(condition[:name], module_type))
        copyable_data(:req_group_list, condition[:value]) if condition[:name].eql?('wf_requester_groups')
        copyable_data(:asset_list, condition[:value]) if %w(associated_asset_ids impacted_service_ids).include?(condition[:name]) || (Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(condition[:field_type]) && asset_lookup_data_source?(condition[:name], module_type))
        @copyable_lists[:tags_list] = @copyable_lists[:tags_list] | (condition[:value].is_a?(String) ? Array(condition[:value]) : condition[:value]) if condition[:name].eql?('tag_names') && condition[:value].present?
        sub_condition_data(condition)
      end
    end
  end

  def action_node
    workflow_nodes(:action).find_each(batch_size: 300) do |node|
      @node_context = node
      next unless Regexp.new(ACTION_NODE_LIST.join('|')).match(node.data.to_s)
      module_type = node.data[:target]
      node_context_data.each do |action|
        action.deep_symbolize_keys!
        action_meta_data(action, module_type)
      end
    end
  end

  def reader_node
    workflow_nodes(:reader).find_each(batch_size: 300) do |node|
      @node_context = node
      module_type = node.data.dig(:evaluate_type)
      asset_display_ids = []
      node_context_data.each do |reader_condition|
        copyable_data(:users_list, reader_condition[:value]) if reader_condition[:lookup_type].eql?('requester_id')
        asset_display_ids << reader_condition[:value].to_i if 'assets'.eql?(module_type) && reader_condition[:name].eql?('display_id') && reader_condition[:value].to_i > 0
      end
      copyable_data(:asset_list, Cmdb::ConfigItem.where(display_id: asset_display_ids).ids)
    end
  end

  def subflow_def_node
    subflow_defs = @workflow_context.subflow_defs
    return if subflow_defs.blank?
    subflow_defs.each do |subflow_def|
      subflow_def.output_data.each do |output|
        next unless output[:type] == Workflow::SubflowDef::DATA_TYPES[:fs_object] && output[:value].is_a?(Hash)
        output = output.deep_symbolize_keys!
        copyable_data(:users_list, output.dig(:value, :value)) if USER_FS_OBJECTS.include?(output.dig(:fs_object, :name)) && output.dig(:value, :value).to_i > 0
        copyable_data(:asset_list, output.dig(:value, :value)) if output.dig(:fs_object, :name).eql?('assets') && output.dig(:value, :value).to_i > 0
      end
    end
  end

  def subflow_node
    workflow_nodes(:subflow).find_each(batch_size: 300) do |subflow_node|
      next unless processable_subflow_node?(subflow_node)
      process_subflow_node_mappings(subflow_node)
    end
  end

  def processable_subflow_node?(subflow_node)
    subflow_node.data.present? && subflow_node.data[:mappings].present?
  end

  def process_subflow_node_mappings(subflow_node)
    subflow = subflow_node.node_mapping.workflow
    subflow_def = subflow.subflow_defs.find_by(wf_node: Workflow::SubflowDef::TYPES[:subflow])
    input_data = symbolize_input_data(subflow_def.input_data)
    mappings = symbolize_mappings(subflow_node.data[:mappings])
    data_by_key = input_data.index_by { |item| item[:key] }
    enrich_mappings_with_fs_object_type(mappings, data_by_key)
    process_mappings_for_copyable_data(mappings)
  end

  def symbolize_input_data(input_data)
    input_data.map(&:deep_symbolize_keys!)
  end

  def symbolize_mappings(mappings)
    mappings.map(&:deep_symbolize_keys!)
  end

  def enrich_mappings_with_fs_object_type(mappings, data_by_key)
    mappings.each do |mapping|
      key = mapping[:key]
      mapping[:fs_object_type] = data_by_key[key]&.dig(:fs_object, :name)
    end
  end

  def process_mappings_for_copyable_data(mappings)
    mappings.each do |mapping|
      mapping.deep_symbolize_keys!
      next unless mapping[:value].is_a?(Hash)
      process_user_list_mapping(mapping)
      process_asset_list_mapping(mapping)
    end
  end

  def process_user_list_mapping(mapping)
    value = mapping.dig(:value, :value)
    return unless USER_FS_OBJECTS.include?(mapping.dig(:fs_object_type)) && value.to_i > 0
    copyable_data(:users_list, value)
  end

  def process_asset_list_mapping(mapping)
    value = mapping.dig(:value, :value)
    return unless mapping.dig(:fs_object_type).eql?('assets') && value.to_i > 0
    copyable_data(:asset_list, value)
  end

  def event_node
    module_type = @workflow_context.module_type
    @workflow_context.events.find_each(batch_size: 300) do |event_node|
      next unless Regexp.new(EVENT_NODE_REGEX.join('|')).match(event_node.data.to_s)
      event_node.data[:events].each do |config|
        config.deep_symbolize_keys!
        next unless config[:field_type].eql?('custom_lookup')
        if user_lookup_data_source?(config[:name], module_type)
          copyable_data(:users_list, config[:from])
          copyable_data(:users_list, config[:to])
        elsif Account.current.can_show_im? && asset_lookup_data_source?(config[:name], module_type)
          copyable_data(:asset_list, config[:from])
          copyable_data(:asset_list, config[:to])
        end
      end
    end
  end

  def workflow_nodes(type)
    @workflow_context.nodes.where(wf_node: Workflow::WORKFLOW_CONSTANTS[type])
  end

  def copyable_data(type, value)
    return if value.blank?
    case value.class.name
    when 'Integer', 'String', 'ActiveSupport::SafeBuffer'
      @copyable_lists[type].push(value.to_i)
    when 'Array'
      value.map!(&:to_i)
      @copyable_lists[type] = @copyable_lists[type] | value
    end
    @copyable_lists[type]
  end

  def node_context_data
    @node_context.data[:all] || @node_context.data[:any] || @node_context.data[:actions]
  end

  def br_copyable_meta
    user_meta_rules = Account.current.business_rules.where("JSON_SEARCH(rule_data, 'one', 'requester_id') IS NOT NULL OR JSON_SEARCH(rule_data, 'one', 'reporting_manager_id') IS NOT NULL OR JSON_SEARCH(rule_data, 'all', 'all_users') IS NOT NULL OR JSON_SEARCH(rule_data, 'all', 'requesters') IS NOT NULL")
    br_copyable_user(user_meta_rules)
    asset_meta_rules = Account.current.business_rules.where("JSON_SEARCH(rule_data, 'one', 'assets') IS NOT NULL")
    br_copyable_assets(asset_meta_rules)
    rg_meta_rules = Account.current.business_rules.where("JSON_SEARCH(rule_data, 'one', 'group_ids') IS NOT NULL AND module_type = #{BusinessRules::Constants::MODULE_TYPE[:service_request]}")
    br_copyable_rg(rg_meta_rules)
  end

  def all_agents_users
    users_from_all_agents = Account.current.all_agents.where('users.user_role is null').or(User.non_system_and_guest_users).pluck(:user_id)
    copyable_data(:users_list, users_from_all_agents)
  end

  def agentgroups_users
    users_from_agentgroups = Account.current.agent_groups.where(group_id: Account.current.cabs.ids).pluck(:user_id)
    copyable_data(:users_list, users_from_agentgroups)
  end

  def agent_group_approval_users
    users_from_agent_group_approval = Account.current.approval_module_mappings.requested.where(actionable_type: 'Group').pluck(:actionable_data)
    copyable_data(:users_list, users_from_agent_group_approval)
  end

  def departments_users
    user_from_depts = Account.current.departments.where.not(head_id: nil).pluck(:head_id)
    user_from_depts.concat(Account.current.departments.where.not(prime_user_id: nil).pluck(:prime_user_id)) if Account.current.can_show_im?
    copyable_data(:users_list, user_from_depts)
  end

  def contact_fields_users
    users_from_contact_fields = ContactFieldData.where(user_id: @copyable_lists[:users_list].flatten.to_a, account_id: Account.current.id).where.not(long_uc01: nil).pluck(:long_uc01)
    copyable_data(:users_list, users_from_contact_fields)
  end

  def sla_and_ola_policies_users_and_assets
    condition_sql = 'conditions REGEXP ?', 'custom_lookup|custom_multi_lookup'
    sla_policies = Account.current.sla_policies.where(condition_sql)
    ola_policies = Account.current.ola_policies.where(condition_sql)
    (sla_policies + ola_policies).compact.each do |policy|
      condition_array = policy.conditions['any'] || policy.conditions['all']
      condition_array.each do |con|
        copyable_data(:users_list, con['value']) if USER_LOOKUP_SOURCES.include?(con['data_source'])
        copyable_data(:asset_list, con['value']) if 'assets'.eql?(con['data_source'])
      end
    end
  end

  def business_cal_users
    business_cal = Account.current.business_calendar.where('condition_data REGEXP ?', 'custom_lookup|custom_multi_lookup')
    business_cal.each do |bcal|
      condition_array = bcal.condition_data['any'] || bcal.condition_data['all']
      condition_array.each do |con|
        copyable_data(:users_list, con['value']) if USER_LOOKUP_SOURCES.include?(con['data_source'])
        copyable_data(:asset_list, con['value']) if 'assets'.eql?(con['data_source'])
      end
    end
    bh_policies_users_and_assets if Account.current.can_show_im?
  end

  def bh_policies_users_and_assets
    bh_policies = Account.current.business_calendar_policies.where('data REGEXP ?', 'custom_lookup|custom_multi_lookup')
    bh_policies.each do |bh_pol|
      condition_array = bh_pol.data['conditions']['any'] || bh_pol.data['conditions']['all']
      condition_array.each do |con|
        copyable_data(:users_list, con['value']) if USER_LOOKUP_SOURCES.include?(con['data_source'])
        copyable_data(:asset_list, con['value']) if 'assets'.eql?(con['data_source'])
      end
    end
  end

  def lookup_data_source(wf_field_name, module_type)
    field_name = multi_filter_name(wf_field_name)
    field = if Account.current.can_show_im?
      fetch_module_lists(module_type).detect { |field| field.all_lookup_field? && (field.prefered_ff_col == field_name || field.name == field_name) }
    else
      Account.current.safe_send("#{module_type}_fields_from_cache").detect { |field| field.all_lookup_field? && (field.prefered_ff_col == field_name || field.name == field_name) }
    end
    field&.data_source
  end

  def fetch_module_lists(module_type)
    mod_type = case module_type.to_sym
    when :ticket, :parent_ticket, :associated_child_tickets, :associated_successor_tickets
      :ticket
    when :problem, :parent_problem
      :problem
    when :change, :parent_change
      :change
    when :release, :parent_release
      :release
    end
    mod_type.present? ? Account.current.safe_send("#{mod_type}_fields_from_cache") : []
  end

  def user_lookup_data_source?(wf_field_name, module_type)
    datasource = lookup_data_source(wf_field_name, module_type)
    LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(datasource)
  end

  def asset_lookup_data_source?(wf_field_name, module_type)
    datasource = lookup_data_source(wf_field_name, module_type)
    LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets] == datasource
  end

  def multi_filter_name(field_name)
    return field_name.split('___')[1].to_s if field_name.split('___')[0].eql?('append') || field_name.split('___')[0].eql?('remove')
    return field_name.to_s
  end

  def br_copyable_user(user_meta_rules)
    user_meta_rules.each do |business_rule|
      (business_rule.condition_data['any'] || business_rule.condition_data['all']).each do |condition|
        copyable_data(:users_list, condition['value']) if %w(requester_id reporting_manager_id).include?(condition['name']) || USER_LOOKUP_SOURCES.include?(condition['data_source'])
      end
      action_array = business_rule.action_data['action']
      action_array.each do |action|
        copyable_data(:users_list, action['value'] || action['values']) if USER_LOOKUP_SOURCES.include?(action['data_source'])
      end
    end
  end

  def br_copyable_rg(rg_meta_rules)
    rg_meta_rules.each do |business_rule|
      (business_rule.condition_data['any'] || business_rule.condition_data['all']).each do |condition|
        copyable_data(:req_group_list, condition['value']) if %w(requester requested_for).include?(condition['evaluate_on']) && condition['name'].eql?('group_ids')
      end
    end
  end

  def br_copyable_assets(asset_meta_rules)
    asset_meta_rules.each do |business_rule|
      (business_rule.condition_data['any'] || business_rule.condition_data['all']).each do |condition|
        copyable_data(:asset_list, condition['value']) if :assets.eql?(condition['data_source']&.to_sym)
      end
      action_array = business_rule.action_data['action']
      action_array.each do |action|
        copyable_data(:asset_list, action['value'] || action['values']) if :assets.eql?(action['data_source']&.to_sym)
      end
    end
  end

  def sub_condition_data(condition)
    condition[:subconditions].each do |_id, sub_condition|
      sub_condition.each do |sub_condition_hash|
        next unless sub_condition_hash[:value]
        copyable_data(:users_list, sub_condition_hash[:value]) if USER_LOOKUP_SOURCES.include?(sub_condition_hash[:data_source])
        copyable_data(:asset_list, sub_condition_hash[:value]) if sub_condition_hash[:data_source].eql?('assets')
      end
    end
  end

  def send_approval_meta(action)
    return send_approval_meta_v2(action) if action.key?(:meta)
    value = action[:value]
    if value.is_a?(Hash)
      copyable_data(:users_list, value['user_data']) if value['user_data'].present?
      copyable_data(:users_list, value['cab_agents']) if value['cab_agents'].present?
      value = value.values[0] unless value['user_data'].present? && value['cab_agents'].present?
    end
    copyable_data(:users_list, value)
  end

  def send_approval_meta_v2(action)
    valid_user_types = %w[const_users user_data cab_agents]
    value = action[:value].filter_map { |item| item[:value] if valid_user_types.include?(item[:type]) }
    copyable_data(:users_list, value)
    send_approval_meta(action[:V1]) if action[:V1]
  end

  def send_email_to_meta(action)
    if action[:email_to].is_a?(Hash)
      Workflow::BaseSendEmailTransformer.email_options.each do |type|
        user_value = action.dig(type, :user)
        copyable_data(:users_list, user_value)
        req_groups = action.dig(type, 'rg_list') || action.dig(type, :rg_list)
        copyable_data(:req_group_list, req_groups)
      end
    else
      user_value = action[:email_to].split(',')
      copyable_data(:users_list, user_value)
    end
  end

  # rubocop:disable all
  def action_meta_data(action, module_type)
    if action[:name].eql?('send_approval_mail') || action[:name].eql?('user_id')
      send_approval_meta(action)
    elsif %w(set_requester set_request_for add_a_cc).include?(action[:name])
      (action[:value].to_s.to_i > 0) && (copyable_data(:users_list, action[:value]))
    elsif action[:name].eql?('send_email_to')
      send_email_to_meta(action)
    elsif Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(action[:field_type])
      copyable_data(:users_list, action[:value]) if user_lookup_data_source?(action[:name], module_type)
      copyable_data(:asset_list, action[:value]) if asset_lookup_data_source?(action[:name], module_type)
    elsif action[:name].eql?('remove_tag')
      tag_value = action[:value].is_a?(String) ? Array(action[:value]) : action[:value]
      @copyable_lists[:tags_list] = @copyable_lists[:tags_list] | tag_value
    end
  end
  # rubocop:enable all

  def lookup_field_cond_meta
    add_req_group_lookup_data('ticket')
    add_req_group_lookup_data('change')
  end

  def get_field_options(field)
    field_options = {}
    begin
      field_options = JSON.parse(field.field_options)
    rescue
      field_options = field.field_options
    end
    field_options&.with_indifferent_access || {}
  end

  def add_req_group_lookup_data(module_type)
    Account.current.safe_send("all_#{module_type}_lookup_fields").each do |_prefered_ff_col, field|
      next if field.data_source != LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters]
      get_field_options(field)['conditions'].each do |cond|
        next if cond['name'] != 'requester_group_id'
        copyable_data(:req_group_list, cond['value'])
      end
    end
  end
end
