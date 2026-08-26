module ActivitiesLog::Transformers::Modules::EventNodesTransformer
  # frozen_string_literal: true

  # these constant mappings are used to transform Audit-logs workflow activities payload while consuming from hypertrail
  EVENT_LABELS = { ticket_action: :ticket, incident: :incident, major_incident: :major_incident, service_request: :service_request, category: :category_updated,
                   requested_item_added: :requested_item_added, any_requested_item_added: :any_requested_item_added, requested_item_field: :requested_item_field, priority: :priority, impact: :impact,
                   urgency: :urgency, ticket_type: :type, status: :status, source: :source, approval_status: :approval_status_changed, due_by: :due_date,
                   time_sheet_action: :time_entry, group_id: :group, responder_id: :agent, note_type: :note_type, reply_sent: :reply, only_reply_sent: :only_reply, customer_feedback: :customer_feedback_rating,
                   child_ticket_added: :child_is_added, owner_id: :agent, note: :note, problem_workaround: :work_around_is_added,
                   problem_solution: :solution_is_added, risk: :risk_is_changed, change_type: :change_type_is_changed, planned_start_date: :planned_start_date,
                   planned_end_date: :planned_end_date, release_type: :release_type_is_changed, task_action: :task, due_date: :due_date, associated_asset_added: :associated_asset_added, associated_d42_asset_added: :associated_inventory_asset_added, associated_d42_device_added: :associated_inventory_device_added, associated_d42_resource_added: :associated_inventory_resource_added, associated_d42_business_service_added: :associated_business_service_added, impacted_d42_business_service_added: :impacted_business_service_added,
                   impacted_service_added: :impacted_service_added, acknowledged_by_id: :acknowledged, workspace_id: :workspace, case: :case, query: :query, request: :request, issue: :issue, department_id_value: :department_id_value,
                   month: :month, year: :year, quarter: :quarter, add_replies: :only_reply, agent_manually: :agent_manually, major_incident_type: :major_incident, requested_item_stage: :requested_item_stage}.freeze

  SYSTEM_EVENTS = [:email_delivery_failed, :fr_response_sla_violated, :ola_violated, :sla_violated].freeze

  ASSET_EVENT_LABELS = {asset_action: :asset, department_id: :department_is_updated, user_id: :used_by_is_updated, end_of_life: :eol_is_updated, impact: :impact_is_changed,
                         location_id: :location_is_changed, agent_id: :managed_by_is_changed, group_id: :group_is_changed, ci_type_id: :asset_type_is_changed}.freeze

  def workflow_event_create(changes)
    node_initialise(changes, :create)
    process_event_create
  end

  def process_event_create
    get_event_title
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:create, :event)
    # get linkage info
    event_name = @changes.delete(:name)
    event_performer = @changes.delete(:performer)
    transform_changes_for_event
    # get performer
    get_performer(event_performer)
    # get label
    get_node_name(event_name, 'event')
    get_next_node_linkage_on_create(:event)
    @humanized_changes
  end

  def workflow_event_update(changes)
    node_initialise(changes, :update)
    process_event_update
  end

  def process_event_update
    return {} if @changes.blank?
    get_event_title
    event_name = @changes.delete(:name)
    event_performer = @changes.delete(:performer)
    @humanized_changes[:sub_contents] ||= []
    transform_changes_for_event
    # get performer
    get_performer(event_performer)
    # get label
    get_node_name(event_name, 'event')
    @humanized_changes
  end

  def workflow_event_destroy(changes)
    node_initialise(changes, :destroy)
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:delete, :event)
    @humanized_changes
  end

  def get_performer(event_performer)
    return if event_performer.nil?
    label = I18n.t('admin.workflow.action.event_performed')
    performer_type_ids = event_performer[:type_id]
    old_performer_type, new_performer_type = handle_performer_type(performer_type_ids) if performer_type_ids
    old_agent_names, new_agent_names = event_performer.dig(:members, :name) if event_performer.key?(:members)
    old_performer_names = preprocess_performer_values(old_agent_names, old_performer_type)
    new_performer_names = preprocess_performer_values(new_agent_names, new_performer_type)
    get_humanized_changes_for_single_event(label, old_performer_names, new_performer_names, :performer) if performer_type_ids
    handle_system_check(event_performer) if Account.current.system_trigger_workflow_enabled? && event_performer[:system].present?
  end

  def handle_system_check(event_performer)
    if event_performer[:system].flatten.last.eql?(0)
      @humanized_changes[:sub_contents] << I18n.t('audit_log.workflow.system_enabled')
    elsif event_performer[:system].flatten.last.eql?(nil)
      @humanized_changes[:sub_contents] << I18n.t('audit_log.workflow.system_disabled')
    end
  end

  def handle_performer_type(performer_type_ids)
    return performer_type_ids.map { |value| get_performer_type_name(value) } unless Account.current.system_trigger_workflow_enabled?
    if performer_type_ids.first.nil?
      [nil, get_performer_type_name(performer_type_ids.last.to_i)]
    elsif performer_type_ids.last.nil?
      [get_performer_type_name(performer_type_ids.last.to_i), nil]
    elsif !performer_type_ids.include?(nil)
      performer_type_ids.map { |value| get_performer_type_name(value) }
    end
  end

  def preprocess_performer_values(agent_names, performer_type)
    if agent_names.present?
      agent_names = (agent_names.is_a?(Array) ? agent_names.join(', ') : agent_names)
      "#{performer_type} : #{agent_names}"
    elsif performer_type.present?
      performer_type
    end
  end

  def event_trans(key, options = {})
    I18n.t("audit_log.workflow.event.#{key}", **options)
  end

  def get_humanized_changes_from_to_event(label, old_from_val, new_from_val, old_to_val, new_to_val)
    label, parsed_old_val, parsed_new_val = preprocess_from_to_values(label, old_from_val, new_from_val, old_to_val, new_to_val)
    get_humanized_changes_for_event(:default_event, label, parsed_old_val, parsed_new_val)
  end

  def preprocess_from_to_values(label, old_from_val, new_from_val, old_to_val, new_to_val)
    event_label = event_trans('node.label_from', {label: label})
    old_val = parse_from_to_value(old_from_val, old_to_val) if old_from_val.present?
    new_val = parse_from_to_value(new_from_val, new_to_val) if new_from_val.present?
    return event_label, old_val, new_val
  end

  def parse_from_to_value(from_val, to_val)
    parsed_from_val = (from_val.is_a?(Array) ? from_val.join(', ') : from_val)
    parsed_to_val = (to_val.is_a?(Array) ? to_val.join(', ') : to_val)
    event_trans('node.to', {from_val: parsed_from_val, to_val: parsed_to_val})
  end

  def preprocess_single_values(old_val, new_val, label)
    parsed_old_val = (old_val.is_a?(Array) ? old_val.join(', ') : old_val) if old_val.present?
    parsed_new_val = (new_val.is_a?(Array) ? new_val.join(', ') : new_val) if new_val.present?
    return label, parsed_old_val, parsed_new_val
  end

  def get_humanized_changes_for_single_event(label, old_val, new_val, key = :default_event)
    label, parsed_old_val, parsed_new_val = preprocess_single_values(old_val, new_val, label)
    get_humanized_changes_for_event(key, label, parsed_old_val, parsed_new_val)
  end

  def get_humanized_changes_for_schedule(changes)
    old_val, new_val = changes[:timezone]
    if old_val.blank?
      options = {value: new_val}
      @humanized_changes[:sub_contents] << I18n.t("audit_log.workflow.schedule.create.timezone", **options)
    else
      options = {old_value: old_val, new_value: new_val}
      @humanized_changes[:sub_contents] << I18n.t("audit_log.workflow.schedule.update.timezone", **options)
    end
  end

  def get_humanized_changes_for_event(key, label, old_val, new_val)
    if old_val.blank?
      options = {label: label, value: new_val}
      @humanized_changes[:sub_contents] << event_trans("node.create.#{key}", options)
    elsif Account.current.system_trigger_workflow_enabled? && new_val.blank? && old_val.present?
      @humanized_changes[:sub_contents] << I18n.t('audit_log.workflow.user_disabled')
    elsif new_val.present?
      options = {label: label, old_val: old_val, new_val: new_val}
      @humanized_changes[:sub_contents] << event_trans("node.update.#{key}", options)
    else
      options = {label: label, value: old_val}
      @humanized_changes[:sub_contents] << event_trans("node.destroy.#{key}", options)
    end
  end

  def get_event_title
    @humanized_changes[:content] = event_trans("#{@operation}.event_title", {event_title: @properties[:node_name]&.strip })
  end

  def get_module_action_values(key)
    case key
    when 'create'
      case @module_type
      when :problem
        I18n.t('observer_events.reported')
      when :ticket
        I18n.t('ticket.raised')
      else
        I18n.t('observer_events.created')
      end
    when 'update', 'updated'
      I18n.t('ticket.updated')
    when 'delete'
      I18n.t('ticket.deleted')
    when 'marked_spam'
      I18n.t('ticket.marked_spam')
    when 'added'
      I18n.t('ticket.new_time_entry')
    end
  end

  def get_note_type_values(key)
    case key
    when 'public', 'private'
      (@module_type == :ticket) ? I18n.t("ticket.#{key}_note") : I18n.t("itil.shared.note_form.#{key}_note")
    when '--'
      I18n.t('any_val.any')
    end
  end

  # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
  def transform_changes_for_event
    event_changes = @changes.sort_by { |key, _value| key[/\d+/].to_i }.to_h.deep_symbolize_keys
    event_changes.each do |key, event_change|
      string_key = key.to_s.sub(/\d*_/, '')
      key = string_key.to_sym
      label = get_event_labels(key) if !string_key.include?'custom_'
      case key
      when :ticket_action, :incident, :service_request, :case, :query, :request, :issue, :major_incident, :time_sheet_action, :requested_item_field, :itil_action, :asset_action, :task_action
        old_event_val, new_event_val = event_change.map { |value| get_module_action_values(value) }
        get_humanized_changes_for_single_event(label, old_event_val, new_event_val)
      when :note_type
        old_note_type, new_note_type = event_change.map { |value| get_note_type_values(value) }
        get_humanized_changes_for_single_event(label, old_note_type, new_note_type)
      when :customer_feedback
        old_feedback, new_feedback = dropdown_array_checker(key, event_change)
        get_humanized_changes_for_single_event(label, old_feedback, new_feedback)
      when :priority, :impact, :ticket_type, :urgency, :approval_status, :risk, :change_type, :release_type, :major_incident_type, :requested_item_stage
        old_from_val, new_from_val = dropdown_array_checker(key, event_change[:from_id])
        old_to_val, new_to_val = dropdown_array_checker(key, event_change[:to_id])
        get_humanized_changes_from_to_event(label, old_from_val, new_from_val, old_to_val, new_to_val)
      when :requested_item_added
        old_requested_item, new_requested_item = event_change[:name]
        get_humanized_changes_for_single_event(label, old_requested_item, new_requested_item)
      when :group_id, :responder_id, :owner_id, :agent_id, :ci_type_id, :location_id, :status, :source, :workspace_id, :department_id_value
        old_from_val, new_from_val = event_change[:from_name]
        old_to_val, new_to_val = event_change[:to_name]
        get_humanized_changes_from_to_event(label, old_from_val, new_from_val, old_to_val, new_to_val)
      when :category
        old_from_category, new_from_category = event_change[:from_category]
        old_to_category, new_to_category = event_change[:to_category]
        get_humanized_changes_from_to_event(label, old_from_category, new_from_category, old_to_category, new_to_category)
      when :due_by, :reply_sent, :only_reply_sent, :child_ticket_added, :problem_workaround, :problem_solution, :note, :planned_start_date,
        :planned_end_date, :department_id, :user_id, :due_date, :any_requested_item_added, :associated_asset_added, :associated_d42_asset_added, :associated_d42_device_added, :associated_d42_resource_added, :associated_d42_business_service_added, :impacted_service_added, :end_of_life, :add_replies, :year, :quarter, :month, :agent_manually, :email_delivery_failed, :fr_response_sla_violated, :ola_violated, :sla_violated
        # "send_email_to_requester"=>{:operation=>"created"}
        get_changes_for_event_without_values(event_change, label)
      when :schedule
        get_humanized_changes_for_schedule(event_change)
      else
        # to handle custom fields
        handle_custom_field_changes(key, event_change)
      end
    end
  end
  # rubocop:enable Metrics/AbcSize, Metrics/MethodLength

  def handle_custom_field_changes(key, changes_hash)
    return @humanized_changes[:sub_contents] << event_trans('node.destroy.event_without_values', { label: changes_hash[:field_name] }) if changes_hash[:field_deleted].present?

    label = get_custom_label_for_event(changes_hash[:field_name], key)
    case key
    when :custom_text, :custom_paragraph, :custom_number, :custom_decimal, :custom_multi_select_dropdown, :custom_multi_lookup
      get_changes_for_event_without_values(changes_hash, label)
    when :custom_dropdown, :custom_lookup
      old_from_val, new_from_val = changes_hash[:from_value]
      old_to_val, new_to_val = changes_hash[:to_value]
      get_humanized_changes_from_to_event(label, old_from_val, new_from_val, old_to_val, new_to_val)
    when :custom_checkbox
      checkbox_hash = { '1' => I18n.t('selected'), '0' => I18n.t('not_selected')}
      old_val, new_val = [checkbox_hash[changes_hash.dig(:id, 0)], checkbox_hash[changes_hash.dig(:id, 1)]]
      get_humanized_changes_for_single_event(label, old_val, new_val)
    when :custom_nested_field
      old_from_category, new_from_category = changes_hash[:from_category]
      old_to_category, new_to_category = changes_hash[:to_category]
      get_humanized_changes_from_to_event(label, old_from_category, new_from_category, old_to_category, new_to_category)
    end
  end

  def get_changes_for_event_without_values(event, label)
    key = (event[:operation] == 'created') ? 'create' : 'destroy'
    @humanized_changes[:sub_contents] << event_trans("node.#{key}.event_without_values", {label: label})
  end

  def get_event_labels(key)
    if @module_type.eql?(:change) && Itil::ChangeConstants::DEFAULT_EDITABLE_FIELDS.include?(key.to_sym)
      I18n.t('observer_events.renamed_default_field', field_name: Itil::ChangeField.change_fields_custom_labels[key.to_sym])
    elsif @module_type.eql?(:ticket) && Helpdesk::TicketField.customised_labels_for_default_fields[key]
      I18n.t('observer_events.renamed_default_field', field_name: Helpdesk::TicketField.customised_labels_for_default_fields[key])
    elsif key.eql?(:department_id_value) && @module_type.eql?(:ticket)
      ::Account.current.features_included?(:msp_plugin) ? I18n.t('observer_events.company_is_updated') : I18n.t('observer_events.department_is_updated')
    elsif SYSTEM_EVENTS.include?(key)
      I18n.t("observer_events.#{@workflow_module_type.eql?(:ittask) ? 'task' : @module_type.to_s}_events.#{key}")
    else
      event_label = (key == :itil_action) ? @module_type : (@module_type == :configitem) ? ASSET_EVENT_LABELS[key] : EVENT_LABELS[key]
      I18n.t("observer_events.#{event_label}")
    end
  end

  def get_custom_label_for_event(field_name, field_type)
    RailsFullSanitizer.sanitize("#{field_name} #{field_type.eql?(:custom_checkbox) ? I18n.t('event.is') : I18n.t('event.updated')}")
  end

  def get_performer_type_name(performer_type)
    return if performer_type.nil?
    performer_value = RuleEngine::Performer::PERFORMER_LIST_BY_VALUE[performer_type.to_i]
    I18n.t("admin.observer_rules.#{performer_value}")
  end
end
