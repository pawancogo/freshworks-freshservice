# frozen_string_literal: true
module Itil::WorkflowEventCentralMethods
  include ::Itil::WorkflowNodeCentralMethods

  def push_to_central_v2?
    # dont log hidden event changes in audit log
    # dont log bulk event delete in audit log
    # dont log if model_changes contains only event flow changes on update
    # audit_prev_node_id is set, only if a event is deleted manually
    # dont_audit_draft, is set while creating a version of workflow
    # For hidden events collect the flow changes to include the prev and next node
    return if invisible? || (destroyed? && audit_prev_node_id.nil?) || (!destroyed? && !(model_changes.key?(:data) || model_changes.key?(:label))) || @dont_audit_draft
    true
  end

  # rubocop:disable Metrics/AbcSize
  def parse_model_changes(_changes)
    Sharding.run_on_replica do
      filtered_changes = {}
      @module_type = _changes[:module_type].to_sym
      return unless [:ticket, :problem, :change, :release, :configitem, :ittask, :applicationuser].include?@module_type
      event_changes = _changes[:data]
      old_name, new_name = _changes[:label]
      filtered_changes[:name] = [old_name, new_name] if old_name.to_s.strip != new_name.to_s.strip
      return filtered_changes unless event_changes.present?
      workflow_type = event_changes[1].try(:key?, :schedule_data) ? :schedule : :event
      performer_changes = get_performer_changes(event_changes) if @module_type == :ticket || Account.current.system_trigger_workflow_enabled?
      filtered_changes[:performer] = performer_changes if performer_changes.present?
      old_events = (workflow_type.eql?(:event) ? event_changes.dig(0, :events) : event_changes.dig(0, :schedule_data)) || {}
      new_events = (workflow_type.eql?(:event) ? event_changes.dig(1, :events) : event_changes.dig(1, :schedule_data)) || {}
      if workflow_type.eql?(:schedule)
        filtered_changes.merge!(get_schedule_changes(old_events, new_events))
      else
        filtered_changes.merge!(compare_fields_by_position(old_events, new_events)) if old_events.present? || new_events.present?
      end
      filtered_changes
    end
  end
  # rubocop:enable Metrics/AbcSize

  def get_performer_changes(event_changes)
    # {:performer=>{:type=>"1", :members=>["1563", "1186"]}
    old_performer_type = event_changes.dig(0, :performer, :type)
    new_performer_type = event_changes.dig(1, :performer, :type)
    old_user_ids = event_changes.dig(0, :performer, :members)
    new_user_ids = event_changes.dig(1, :performer, :members)
    if Account.current.system_trigger_workflow_enabled?
      old_system = event_changes.dig(0, :performer, :system_type)
      new_system = event_changes.dig(1, :performer, :system_type)
    end
    old_user_ids = Array('--') if (old_performer_type == '1') && old_user_ids.nil?
    new_user_ids = Array('--') if (new_performer_type == '1') && new_user_ids.nil?
    sorted_old_user_ids = (old_user_ids || []).sort
    sorted_new_user_ids = (new_user_ids || []).sort
    changes = {}
    changes[:type_id] = [old_performer_type, new_performer_type] if old_performer_type != new_performer_type
    changes[:members] = get_field_changes(old_user_ids, new_user_ids, :performer) if sorted_old_user_ids != sorted_new_user_ids
    changes[:system] = [old_system, new_system] if (old_system || new_system) && (old_system != new_system)
    changes
  end

  def get_schedule_changes(old_schedule, new_schedule)
    return {} if old_schedule[:timezone].eql?(new_schedule[:timezone])
    { schedule: { timezone: [old_schedule[:timezone], new_schedule[:timezone]] } }
  end

  def compare_field_values(old_event, new_event, position)
    event_changes = {}
    target_event_name = (old_event[:name] || new_event[:name]).to_sym
    case target_event_name
    when :ticket_action, :incident, :major_incident, :service_request, :case, :query, :request, :issue, :note_type, :time_sheet_action, :requested_item_field, :itil_action, :asset_action, :task_action, :customer_feedback
      # {:name=>"ticket_action", :value=>"create"}
      target_event_changes = [old_event[:value], new_event[:value]] if old_event[:value] != new_event[:value]
    when :priority, :impact, :ticket_type, :urgency, :approval_status, :risk, :change_type, :release_type, :major_incident_type, :requested_item_stage
      # {:name=>"priority", :from=>"--", :to=>"2"}
      target_event_changes = build_event_dropdown_changes(old_event, new_event)
    when :due_by, :reply_sent, :only_reply_sent, :child_ticket_added, :problem_workaround, :problem_solution, :note, :planned_start_date,
      :planned_end_date, :department_id, :user_id, :due_date, :any_requested_item_added, :associated_asset_added, :associated_d42_asset_added, :associated_d42_resource_added, :associated_d42_device_added, :associated_d42_business_service_added, :impacted_service_added, :impacted_d42_business_service_added, :end_of_life, :agent_manually, :add_replies, :month, :quarter, :year, :custom, :email_delivery_failed, :fr_response_sla_violated, :ola_violated, :sla_violated
      # {:name=>"due_by"}
      target_event_changes = get_operation_type(old_event, new_event)
    when :requested_item_added
      # {:name=>"requested_item_added", :value=>"2059"}
      target_event_changes = get_field_changes(old_event[:value], new_event[:value], target_event_name)
    when :group_id, :responder_id, :owner_id, :agent_id, :ci_type_id, :location_id, :workspace_id, :department_id_value
      # {:name=>"responder_id", :from=>"1203", :to=>""}
      target_event_changes = get_event_changes(old_event, new_event, target_event_name)
    when :category, :status, :source
      target_event_changes = send("get_#{target_event_name}_changes", old_event, new_event)
    else
      target_event_changes, target_event_name = get_custom_field_changes(old_event, new_event, target_event_name)
    end
    event_changes["#{position}_#{target_event_name}"] = target_event_changes if target_event_changes.present?
    event_changes
  end

  def get_custom_field_changes(old_event, new_event, event_name)
    field_type_from_db, target_event_name = get_custom_field_type_and_label(event_name)
    field_type = get_custom_field_type_for_module(old_event, new_event, field_type_from_db)
    return unless field_type.to_s.include?('custom_') || field_type == 'nested_field'
    case field_type
    when 'custom_text', 'custom_paragraph', 'custom_number', 'custom_decimal', 'custom_multi_select_dropdown', 'custom_multi_lookup'
      target_event_changes = get_operation_type(old_event, new_event)
    when 'custom_dropdown'
      target_event_changes = get_custom_dropdown_changes(old_event, new_event, field_type_from_db)
    when 'custom_checkbox'
      target_event_changes = build_dropdown_changes(old_event, new_event)
    when 'nested_field'
      field_type = 'custom_nested_field'
      target_event_changes = get_category_changes(old_event, new_event)
    when 'custom_lookup'
      lookup_field_values(old_event) if old_event.present?
      lookup_field_values(new_event) if new_event.present?
      target_event_changes = get_custom_dropdown_changes(old_event, new_event, field_type_from_db)
    end

    target_event_changes[:field_name] = deleted_field_label(target_event_name, field_type, target_event_changes) if target_event_changes.present?

    return target_event_changes, field_type
  end

  def get_custom_field_type_and_label(event_name)
    case @module_type
    when :ticket
      # {:name=>"ff_boolean01", :value=>"1", :field_type=>"custom_checkbox"}
      flexifield_alias = (account.ticket_field_def.to_ff_alias event_name) || event_name
      custom_field_type_and_label_for_module(flexifield_alias)
    when :problem, :change, :release
      # {:name=>"string_pr_01", :value=>"problem created"}
      custom_field_type_and_label_for_module(event_name, :column_name)
    when :ittask
      # Ticket task (and sibling) custom fields are keyed by name like ticket flexi fields
      custom_field_type_and_label_for_module(event_name, :name)
    when :configitem
      # {:name=>"asset_dd_custom_2251", :from=>"First Choice", :to=>"--"}
      custom_field_type_and_label_for_module(event_name)
    end
  end

  def get_custom_dropdown_changes(old_field, new_field, field_type_from_db)
    return if old_field[:from] == new_field[:from] && old_field[:to] == new_field[:to]
    default_hash = {'--' => I18n.t('any_val.any'), '' => I18n.t('none')}
    changes = {}
    [:from, :to].each do |key|
      old_val = old_field[key]
      new_val = new_field[key]
      if @module_type == :configitem && AssetWorkflowUtil::SPECIAL_PLACEHOLDER_FIELDS.include?(field_type_from_db)
        changes["#{key}_id"] = [old_val, new_val]
        changes["#{key}_value"] = get_asset_field_changes(old_val, new_val, field_type_from_db)
      else
        changes["#{key}_value"] = [default_hash[old_val] || old_val, default_hash[new_val] || new_val]
      end
    end
    changes
  end

  def build_event_dropdown_changes(old_field, new_field)
    return if old_field[:from] == new_field[:from] && old_field[:to] == new_field[:to]
    changes = {}
    [:from, :to].each { |key| changes["#{key}_id"] = [old_field[key], new_field[key]] }
    changes
  end

  def get_status_changes(old_event, new_event)
    status_changes = build_event_dropdown_changes(old_event, new_event)
    [:from, :to].each { |key| status_changes["#{key}_name"] = status_changes["#{key}_id"].map { |value| get_status_for_module(value) } } if status_changes.present?
    status_changes
  end

  def get_source_changes(old_event, new_event)
    ticket_source_changes = build_event_dropdown_changes(old_event, new_event)
    [:from, :to].each { |key| ticket_source_changes["#{key}_name"] = ticket_source_changes["#{key}_id"].map { |value| ticket_source(value) } } if ticket_source_changes.present?
    ticket_source_changes
  end

  def get_event_changes(old_event, new_event, event_name)
    changes = {}
    return if old_event[:from] == new_event[:from] && old_event[:to] == new_event[:to]
    table_name = get_table_name_for_field(event_name)
    event_hash = get_hash_based_on_field(event_name)
    [:from, :to].each do |key|
      changes["#{key}_id"] = [old_event[key], new_event[key]]
      changes["#{key}_name"] = fetch_field_name_for_ids(old_event[key], new_event[key], table_name, event_hash)
    end
    changes
  end

  def get_category_changes(old_event, new_event)
    # {:name=>"category", :field_type=>"default_category", :from=>"--", :rule_type=>["nested_rule", "nested_rule"], \
    # :from_nested_rules=>[{:name=>"sub_category", :value=>"--"}, {:name=>"item_category", :value=>"--"}], :to=>"Hardware", \
    # :to_nested_rules=>[{:name=>"sub_category", :value=>"Printer"}, {:name=>"item_category", :value=>""}], \
    # :nested_rule=>[{:name=>"sub_category", :from=>"--", :to=>"Printer"}, {:name=>"item_category", :from=>"--", :to=>""}]}
    category_changes = {}
    [:from, :to].each do |key|
      old_category_list = get_nested_category_values(old_event, key, "#{key}_nested_rules".to_sym)
      new_category_list = get_nested_category_values(new_event, key, "#{key}_nested_rules".to_sym)
      category_changes["#{key}_category"] = [old_category_list, new_category_list]
    end
    return if (category_changes.dig('from_category', 0) == category_changes.dig('from_category', 1)) && (category_changes.dig('to_category', 0) == category_changes.dig('to_category', 1))
    category_changes
  end
end
