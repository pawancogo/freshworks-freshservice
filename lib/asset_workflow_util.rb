# frozen_string_literal: true
module AssetWorkflowUtil
  include Va::Observer::Constants
  include Va::Util
  include Va::Observer::Util

  ASSET_EVENTS = [:deleted, :impact, :location_id, :department_id, :user_id, :agent_id, :group_id, :ci_type_id, :end_of_life, :author_type, :author_id, :last_updated_source, :last_updated_source_id, :workspace_id, :assigned_on]

  ASSET_UPDATED = {asset_action: :update}
  ASSET_DELETED = {asset_action: :delete}
  PLACEHOLDER_SEPARATOR = 'placeholder_separator'
  SPECIAL_PLACEHOLDER_FIELDS = %w(default_product default_vendor default_asset_state default_domain default_aws_region default_aws_account default_health)
  EVENT_ALLOWED_DOM_TYPES = %w(dropdown dropdown_blank integer bigint number text paragraph date)
  FILTER_ALLOWED_DOM_TYPES = %w(bigint number integer text dropdown dropdown_blank checkbox paragraph)
  FILTER_ALLOWED_DOM_TYPES_WITH_DATE = %w(bigint number integer text dropdown dropdown_blank checkbox paragraph date)
  ACTION_ALLOWED_DOM_TYPES = %w(bigint number integer text dropdown dropdown_blank checkbox paragraph)
  CUSTOM_UPDATE_DOM_TYPES = %w(custom_text custom_paragraph custom_number custom_decimal custom_date)
  CF_WF_OPERATOR_TYPES = {
    'custom_dropdown' => 'multi_select_choicelist',
    'custom_checkbox' => 'checkbox',
    'custom_number' => 'numeric',
    'custom_decimal' => 'numeric',
    'custom_bigint' => 'numeric',
    'nested_field' => 'nestedlist',
    'default_category' => 'nestedlist',
    'custom_date' => 'date'
  }

  DOM_TYPE_VS_CF_WF_FIELD_TYPE = {
    'dropdown' => 'custom_dropdown',
    'number' => 'custom_decimal',
    'integer' => 'custom_number',
    'bigint' => 'custom_number',
    'text' => 'custom_text',
    'paragraph' => 'custom_paragraph',
    'checkbox' => 'custom_checkbox',
    'dropdown_blank' => 'nested_field',
    'date' => 'custom_date'
  }

  def process_wf_after_create
    LoadBalancedSidekiqWorker.enqueue(Workflow::ProcessExecution, filter_events)
  end
  alias_method :process_wf_after_update, :process_wf_after_create

  def filter_events
    if transaction_include_any_action?([:create])
      {current_events: {asset_action: :create}, mod_id: id, user_id: fetch_doer_id, mod_class: 'Cmdb::ConfigItem',
      acts_as_tenant: true, account_id: Account.current.id, current_transaction: :create, from_discovery: discovery_transaction?, wf_event_trigger_ids: Current.wf_event_trigger_ids, system_trigger: system_trigger? } # channel_api_sync is D42 sync
    elsif transaction_include_any_action?([:update])
      update_observer_changes
      (@observer_changes || {}).merge! asset_event @observer_changes
      {current_events: @observer_changes, mod_id: id, user_id: fetch_doer_id, mod_class: 'Cmdb::ConfigItem',
      acts_as_tenant: true, account_id: Account.current.id, current_transaction: :update, from_discovery: discovery_transaction?, system_trigger: system_trigger? }
    end
  end

  def discovery_transaction?
    from_discovery || RequestStore.read(:channel_api) || from_cloud_discovery
  end

  def filter_event(filtered, change_key, change_value)
    if change_key == :type_fields
      filtered.merge!(change_value.select { |k, _v| @level_field_events.include?(k) })
    else
      ASSET_EVENTS.include?( change_key ) ? filtered.merge!({change_key => change_value}) : filtered
    end
  end

  def update_observer_changes
    return if !(@observer_changes.key?(:last_updated_source) || @observer_changes.key?(:last_updated_source_id))
    delete_source_id_change
    update_source_id_change if @observer_changes[:last_updated_source]&.include?('User')
  end

  def delete_source_id_change
    @observer_changes.delete(:last_updated_source_id) if !@observer_changes.key?(:last_updated_source) && @observer_changes.key?(:last_updated_source_id) && send('last_updated_source') != 'User'
    @observer_changes.delete(:last_updated_source_id) if @observer_changes.key?(:last_updated_source) && @observer_changes.key?(:last_updated_source_id) && !@observer_changes[:last_updated_source].include?('User')
  end

  def update_source_id_change
    user_index = @observer_changes[:last_updated_source].index('User')
    user_id = @observer_changes.fetch(:last_updated_source_id, [])[user_index] || send('last_updated_source_id')
    @observer_changes[:last_updated_source_id] = [nil, nil]
    @observer_changes[:last_updated_source_id][user_index] = user_id
  end

  def asset_event(current_events)
    return ASSET_DELETED if current_events[:deleted].present? && current_events[:deleted][1]
    return ASSET_UPDATED
  end

  def allow_workflow?
    # Do not process workflow events if the asset is being created/updated during Freshstatus migration.
    # should not process disabled assets. disabled property is not captured in @observer_changes. since it is not included in the event filter.
    # current user present check will block the circular worlflow trigger and when asset is created/updated from discovery, the user will not be set
    return false if Current::StatusPage.fst_data_migration?

    return (!disabled && Account.current.workflow_feature_enabled? && (User.current.present? || discovery_transaction? || system_trigger?))
  end

  def can_process_wf_after_update?
    return false if !allow_workflow? || freshdesk_webhook?
    @level_field_events = ( Sharding.run_on_replica { Cmdb::CiTypeField.event_fields.pluck(:name) | Account.current.nested_fields.pluck(:name) } ).map! &:to_sym
    return false if save_metadata
    @observer_changes = read_metadata.inject({}) do |filtered, (change_key, change_value)|
      filter_event filtered, change_key, change_value
    end
    return false if @observer_changes.blank? || (@observer_changes[:deleted].present? && !@observer_changes[:deleted][1]) # restore is not considered as a triggering event
    true
  end

  def can_process_wf_after_create?
    allow_workflow?
  end

  def fetch_doer_id
    doer_id = system_user_id if system_trigger?
    doer_id ||= User.current.try(:id)
    doer_id
  end
end
