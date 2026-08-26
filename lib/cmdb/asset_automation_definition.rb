# frozen_string_literal: true
module Cmdb::AssetAutomationDefinition
  @@line_separator = '<hr/>'
  @@separator_hash = { name: -1, value: @@line_separator }
  @@event_line_separator = [ -1, :line_separator, nil, nil, nil]
  WF_EVENT_FIELDS = %w(line_separator department_id end_of_life user_id line_separator impact location_id workspace_id agent_id group_id ci_type_id last_updated_source last_updated_source_id)

  private

  # Update ASSET_EVENT_LABELS constant in lib/activities_log/transformers/modules/event_nodes_transformer.rb
  # if any values updated here
  def asset_events_def
    event_fields = Asset::FieldsWrapper.new.workflow_fields('event')
    events_def = [
      [:asset_action, :asset, :dropdown, [ [:create, t('observer_events.created')], [:update, t('observer_events.updated')], [:delete, t('observer_events.deleted')] ], 1]
    ]
    WF_EVENT_FIELDS.each do |event_field|
      next if event_field == 'group_id' && !populate_node_choice(event_field)
      if event_field == 'line_separator'
        events_def << @@event_line_separator
      else
        events_def << event_fields[event_field.to_sym]
      end
    end
    events_def.reject(&:blank?)
  end

  def asset_system_events_def
    []
  end

  # Update get_configitem_labels method in lib/activities_log/transformers/modules/condition_nodes_transformer.rb
  # if any values updated here
  def asset_filters_def(filter_hash)
    filter_hash[:asset] = Asset::FieldsWrapper.new.workflow_fields('filter')
    workspace_agents
    filter_hash[:asset].reject!(&:blank?)
  end

  # Update ASSET_ACTION_LABELS constant in lib/activities_log/transformers/modules/action_nodes_transformer.rb
  # if any values updated here
  def asset_actions_def
    actions_def = Asset::FieldsWrapper.new.workflow_fields('action')
    asset_actions = [
      @@separator_hash,
      {:name => :send_email_to, :value => t('dispatch.send_email_to'), :domtype => :email_select,
        :choices => []},
      { name: :send_email_to_agent, value: t('admin.observer_rule.send_email_to_managed_by'),
        domtype: :email_select, choices: [managed_by_agent], type: 0},
      { name: :send_email_to_group, value: t('admin.observer_rule.send_email_to_managed_by_group'),
        domtype: :email_select, choices: [managed_by_group] , type: 0 },
      { name: :itil_email_to_requester, value: t('admin.observer_rule.send_email_to_used_by'), domtype: :email, type: 0 },
      populate_esm_action(@@separator_hash),
      trigger_webhook_action
    ]
    asset_actions.each { |action| actions_def << action }
    actions_def.reject(&:blank?)
  end

  def asset_impacts
    @asset_impacts ||= Cmdb::ConfigItem.business_impact_list.sort
  end

  def locations
    @locations ||= Cmdb::Location.get_locations(current_account).paginate(page: 1, per_page: 2500) # for now the pagination is fixed(2500 records).  need to incorporate actual pagination
  end

  def asset_types
    @asset_types ||= current_account.ci_types.find_from_cache(:all).map { |type| [type.id, type.label] }
  end

  def add_user_names(data)
    data.collect do |f|
      if f[:name].eql?('user_id')
        if f[:value].blank?
          f[:user_name] = t('none')
          return
        else
          column_value = f[:value]
          if column_value.is_a?(Array)
            used_id_columns = column_value.dup
            used_id_columns.map! { |column_name| (column_name == 'user_id') ? 'id' : column_name }
          else
            used_id_columns = (column_value == 'user_id') ? 'id' : column_value
          end
          users = User.get_users_by_ids(used_id_columns)
        end
        if f[:value].is_a?(Array)
          f[:user_name] = users.map { |user| user }
        else
          user = users.try(:first)
          f[:user_name] = user.try(:second)
        end
      end
    end
  end

  def managed_by_agent
    [0, t('cmdb.items.new.managed_by')]
  end

  def managed_by_group
    [0, t('cmdb.items.new.group')]
  end
end
