# frozen_string_literal: true

module Workflow
  class BaseSendEmailTransformer
    include Va::EmailHelperMethods
    include ParserUtil
    include LookupDataHelperMethods

    attr_reader :act_on, :act_hash, :current_account, :current_workspace, :user_ids,
      :cab_ids, :rg_ids, :receipients, :doer, :external_emails, :ag_ids, :evaluate_on

    ENUM_RECEIPIENTS = {
      0 => 'department_head',
      -2 => 'event_performer',
      -3 => 'reporting_manager',
      -4 => 'ticket_cc',
      -5 => 'requester',
      -6 => 'agent',
      -8 => 'reply_cc',
      -9 => 'cc_emails',
      -10 => 'service_owners'
    }

    EMAIL_OPTIONS_V2 = %i(email_to email_cc email_bcc)

    private_constant :ENUM_RECEIPIENTS

=begin
    Initializes a new instance of the SendEmailTransformer class.
    @param act_hash [Hash] The hash containing workflow action data.
    @param act_on [Object] The evaluate_on/act_on which the action is performed.
    @param doer [Object] The user performing the action.
=end
    def initialize(act_hash, act_on, doer, evaluate_on, format_type: :execution)
      @current_account = Account.current || act_on.account
      @current_workspace = Workspace.current || act_on.workspace
      @act_on = act_on
      @act_hash = act_hash
      @doer = doer
      @user_ids, @cab_ids, @rg_ids, @ag_ids = [], [], [], []
      @format_type = format_type
      @evaluate_on = evaluate_on
      initialize_email_options
    end

    def execution_format
      query_data
      email_to_data = fetch_data_by_type(:email_to)
      email_bcc_data = fetch_data_by_type(:email_bcc)
      email_cc_data = fetch_data_by_type(:email_cc)
      response_hsh = {
        email_config: fetch_email_config,
        email_to: email_to_data[:email_ids].flatten,
        email_cc: email_cc_data[:email_ids].flatten,
        email_bcc: email_bcc_data[:email_ids].flatten,
        meta: email_to_data[:meta_data]
      }
      response_hsh[:meta].merge!(email_cc: email_cc_data[:meta_data], email_bcc: email_bcc_data[:meta_data])
      response_hsh
    end

    # Todo: waas:cleanup
    # This will be cleaned up once we migrate to Workflow Service (WaaS).
    def presentable_format
      {
        init_data: {
          user_info: fetch_users.values,
          rg_list_info: fetch_requester_group.values,
          ag_list_info: fetch_agent_group.values
        }
      }
    end

    def self.email_options
      EMAIL_OPTIONS_V2
    end

    private

    def presentable_format?
      @format_type.eql?(:presentable)
    end

    def initialize_email_options
      if !act_hash[:email_to].is_a?(Hash)
        @user_ids = act_hash[:email_to].split(',')
      else
        Workflow::BaseSendEmailTransformer.email_options.each do |type|
          @user_ids |= act_hash.dig(type, 'user').to_a
          @rg_ids |= act_hash.dig(type, 'rg_list').to_a
          @ag_ids |= act_hash.dig(type, 'ag_list').to_a
        end
      end
      @receipients = Array(@user_ids).each_with_object([]) { |usr_id, arr| arr << usr_id.to_i if usr_id.to_i > 0 }
    end

    # Queries users, cabs, requester_groups data's.
    def query_data
      fetch_users
      fetch_requester_group
    end

    def resolve_external_emails(type)
      memoize_results("@external_emails_#{type}") do
        return [] unless act_hash.is_a?(Hash) && act_hash[type].is_a?(Hash) && act_hash.dig(type, 'external_emails').present?
        emails = substitute_placeholders(act_on, :external_emails, act_hash.dig(type).deep_symbolize_keys).gsub(/\s/, '')
        fetch_valid_emails(emails).first(Va::Action::EXTERNAL_EMAILS_LIMIT)
      end
    end

    def memoize_results(key)
      return instance_variable_get(key) if instance_variable_defined?(key) && instance_variable_get(key).present?
      instance_variable_set key, yield
    end

    def fetch_requester_group
      @requester_groups ||= entity_metadata_for_record_ids(:requester_groups, rg_ids, additional_associations: [:requesters], blueprint_options: { include_workspace_data: "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::BaseConfiguration".constantize.fetch('workspace_data'), include_requester_email: true })
    end

    def fetch_agent_group
      @agent_groups ||= current_account.groups.where(id: ag_ids).collect { |ag| { id: ag.id, name: ag.name, email: ag.agents.collect(&:email) } }.index_by { |hsh| hsh[:id] }
    end

    def fetch_users
      @users ||= entity_metadata_for_record_ids(:all_users, receipients, blueprint_options: { include_workspace_data: "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::BaseConfiguration".constantize.fetch('workspace_data') })
    end

    def fetch_email_config
      @email_config ||= begin
        return unless act_hash[:email_from]
        current_context = current_workspace || current_account
        current_context.email_configs.find_by(id: act_hash[:email_from])
      end
    end

    def fetch_data_by_type(type, response_data: format_response_data)
      fetch_user_data_by_type(type, response_data)
      fetch_req_group_data_by_type(type, response_data)
      fetch_agent_group_data_by_type(type, response_data)
      external_emails = resolve_external_emails(type)
      return response_data if external_emails.blank?
      response_data[:email_ids] << external_emails
      response_data[:email_ids] = response_data[:email_ids].uniq.flatten
      response_data[:meta_data][:external_emails] = external_emails
      response_data
    end

    def format_response_data
      { email_ids: [], meta_data: { users: [], cc_emails: {}, requester_groups: [], agent_groups: [], cabs: [], external_emails: [] } }
    end

    def fetch_user_data_by_type(type, response_data)
      Rails.logger.info("fetch_user_data_by_type act_hash =>  #{act_hash.inspect}, type => #{type}")
      return if act_hash[type].blank?
      usr_ids = (!act_hash[type].is_a?(Hash)) ? act_hash[type].split(',') : act_hash.dig(type, 'user').to_a
      usr_ids.each_with_object(response_data) do |user_id, hsh|
        if user_id.to_i > 0
          next if fetch_users[user_id.to_i].blank?
          hsh[:email_ids] << fetch_users[user_id.to_i][:email]
          hsh[:meta_data][:users] << fetch_users[user_id.to_i]
        else
          resolve_enum_receipients(user_id.to_i, response_data)
        end
      end
    end

    def fetch_req_group_data_by_type(type, response_data)
      return unless act_hash[type].is_a?(Hash)
      act_hash.dig(type, 'rg_list').to_a.each_with_object(response_data) do |rg_id, hsh|
        next if fetch_requester_group[rg_id.to_i].blank? || fetch_requester_group[rg_id.to_i][:email].blank?
        hsh[:email_ids] << fetch_requester_group[rg_id.to_i][:email]
        hsh[:meta_data][:requester_groups] << fetch_requester_group[rg_id.to_i]
      end
    end

    def fetch_agent_group_data_by_type(type, response_data)
      return unless act_hash[type].is_a?(Hash)
      act_hash.dig(type, 'ag_list').to_a.each_with_object(response_data) do |ag_id, hsh|
        ag_id = ag_id.to_i
        next if fetch_agent_group[ag_id].blank? || fetch_agent_group[ag_id][:email].blank?
        hsh[:email_ids] << fetch_agent_group[ag_id][:email]
        hsh[:meta_data][:agent_groups] << fetch_agent_group[ag_id]
      end
    end

    # < ------------------------------- Resolving enum user's email - starts here ------------------------------- >

    def resolve_enum_receipients(user_id, response_data)
      safe_send("resolve_#{ENUM_RECEIPIENTS[user_id]}", response_data)
    end

    def resolve_department_head(resolved_data)
      @department_head ||= act_on.department_head
      return if @department_head.blank?
      resolved_data[:email_ids] << @department_head.email
      resolved_data[:meta_data][:users] << { id: @department_head.id, name: @department_head.name, email: @department_head.email }
    end

    def resolve_reporting_manager(resolved_data)
      @reporting_manager ||= act_on.actual_requester&.reporting_manager
      return if @reporting_manager.blank?
      resolved_data[:email_ids] << @reporting_manager.email
      resolved_data[:meta_data][:users] << { id: @reporting_manager.id, name: @reporting_manager.name, email: @reporting_manager.email }
    end

    def resolve_event_performer(resolved_data)
      @event_performer ||= begin
        doer&.agent? ? doer : nil
      end
      return if @event_performer.blank?
      resolved_data[:email_ids] << @event_performer.email
      resolved_data[:meta_data][:users] << { id: @event_performer.id, name: @event_performer.name, email: @event_performer.email }
    end

    def resolve_requester(resolved_data)
      @requester ||= act_on.actual_requester
      return if @requester.blank?
      resolved_data[:email_ids] << @requester.email
      resolved_data[:meta_data][:users] << { id: @requester.id, name: @requester.name, email: @requester.email }
    end

    def resolve_agent(resolved_data)
      @agent ||= act_on.responder
      return if @agent.blank?
      resolved_data[:email_ids] << @agent.email
      resolved_data[:meta_data][:users] << { id: @agent.id, name: @agent.name, email: @agent.email }
    end

=begin
    Retrieves ignorable emails.
    @return [Array<String>] The ignorable emails.
=end
    def ignorable_emails
      @ignorable_emails ||= begin
        ignorable_emails = current_account.all_email_configs.pluck("LOWER(reply_email), LOWER(to_email)").flatten
        ignorable_emails << current_account.system_user_from_cache.email.downcase
      end
    end
    # < ------------------------------- Resolving enum user's email - ends here ------------------------------- >

    # < ------------------------------- User Lookup Field Handling - starts here ------------------------------ >

    # Override in required transformers
    def lookup_data?
      false
    end

    def handle_user_lookup_data(type)
      lookup_data_value(type).each do |field|
        val = act_on.field_value(field, :id)
        next if val.blank?
        @user_ids << val
        act_hash[type]['resolved_lookup_data'] ||= []
        act_hash[type]['resolved_lookup_data'].concat(Array(val))
        @user_ids.flatten!
      end
    end

    def lookup_data_value(email_type)
      return act_hash.dig(email_type, 'lookup_data') if act_hash.dig(email_type).present?
      return act_hash.dig(:lookup_data) if act_hash.dig(:lookup_data).present? && act_hash.dig(:lookup_data).is_a?(Array)
      return [act_hash.dig(:lookup_data)] if act_hash.dig(:lookup_data).present? && act_hash.dig(:lookup_data).is_a?(String)
      return []
    end

    def fetch_user_lookup_data_by_type(type, response_data)
      resolved_lookup_data(type).each do |user_id|
        next if fetch_users[user_id.to_i].blank?
        response_data[:email_ids] << fetch_users[user_id.to_i][:email]
        response_data[:meta_data][:users] << fetch_users[user_id.to_i]
      end
    end

    def resolved_lookup_data(email_type)
      return [] unless act_hash[email_type].is_a?(Hash) && act_hash.dig(email_type).present?
      act_hash.dig(email_type, 'resolved_lookup_data')
    end
    # < ------------------------------- User Lookup Field Handling - ends here -------------------------------- >
  end
end
