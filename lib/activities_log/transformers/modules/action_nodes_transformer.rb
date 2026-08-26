module ActivitiesLog::Transformers::Modules::ActionNodesTransformer
  include ActivitiesLog::Transformers::Modules::Approval
  # frozen_string_literal: true
  ACTION_LABELS = { priority: 'set_priority_as', impact: 'ticket.set_impact_as', urgency: 'ticket.set_urgency_as', ticket_type: 'set_type_as',
             status: 'set_status_as', approval_status: 'admin.workflow.set_change_approval_status_as', source: 'admin.workflow.set_source', add_note: 'add_note', add_tag: 'add_tags', add_a_cc: 'cc_to',
             add_watcher: 'add_watchers', set_requester: 'admin.workflow.set_requester', set_request_for: 'admin.workflow.set_request_for', share_ticket_with: 'dispatch.share_ticket_with', add_itil_watcher: 'add_watchers', add_task: 'dispatch.add_task', trigger_webhook: 'trigger_webhook', responder_id: 'ticket.assign_to_agent',
             group_id: 'email_configs.info9', send_approval_mail: 'dispatch.send_approval_mail',
             send_email_to_agent: 'send_email_to_agent', approved_by: 'admin.workflow.approved_by', send_email_to_group: 'send_email_to_group', send_email_to_requester: 'send_email_to_requester',
             delete_ticket: 'delete_the_ticket', mark_as_spam: 'mark_as_spam', skip_notification: 'dispatch.skip_notifications', itil_email_to_requester: 'send_email_to_requester',
             risk: 'admin.observer_rule.set_risk_as', change_type: 'admin.observer_rule.set_change_type_as', release_type: 'admin.observer_rule.set_release_type_as',
             notify_before: 'itil.task.notify_before', due_in: 'itil.task.due', owner_id: 'ticket.assign_to_agent', target: 'admin.workflow.action.perform_action', remove_tag: 'remove_tags', due_by: 'set_due_date', update_ticket_due_by: 'set_due_date', workspace_id: 'workspace_id',
             add_responder_group: 'add_responder_group', set_description: 'set_description', generate_document: 'generate_document', approval_group_name: 'js_translations.workflows.approval_group_name', proceed_when: 'js_translations.workflows.execute_workflow_when',
             approval_chain_rule: 'js_translations.workflows.set_approval_chain_rule_as', approval_group_template: 'admin.workflow.email_template'}.freeze

  ASSET_ACTION_LABELS = { impact: 'admin.observer_rule.set_impact_as', location_id: 'admin.observer_rule.set_location_as', user_id: 'admin.observer_rule.set_used_by_as',
             agent_id: 'admin.observer_rule.set_managed_by_as', group_id: 'admin.observer_rule.set_managed_by_group_as', end_of_life: 'admin.observer_rule.set_eol_as', send_email_to: 'dispatch.send_email_to',
             send_email_to_agent:'admin.observer_rule.send_email_to_managed_by', send_email_to_group: 'admin.observer_rule.send_email_to_managed_by_group',
             itil_email_to_requester: 'admin.observer_rule.send_email_to_used_by', trigger_webhook: 'trigger_webhook'}.freeze

  MS_WORKFLOW_SETTER = {
    'update_to_ms' => 'set_field_label_as',
    'add_to_ms' => 'add_option_to_ms',
    'remove_from_ms' => 'remove_option_from_ms',
    'update_to_lf' => 'set_field_label_as'
  }.freeze

  def workflow_action_create(changes)
    node_initialise(changes, :create)
    get_action_title
    @humanized_changes[:sub_contents] ||= []
    # get linkage info
    get_linkage_info(:create, :action)
    action_name = @changes.delete(:name)
    # get target
    get_action_target if @module_type != :configitem
    get_proceed_when
    transform_changes_for_action
    # get label
    get_node_name(action_name, 'action')
    get_next_node_linkage_on_create(:action)
    @humanized_changes
  end

  def workflow_action_update(changes)
    node_initialise(changes, :update)
    return {} if @changes.blank?
    get_action_title
    action_name = @changes.delete(:name)
    @humanized_changes[:sub_contents] ||= []
    # get target
    get_action_target if @module_type != :configitem
    get_proceed_when
    transform_changes_for_action
    # get label
    get_node_name(action_name, 'action')
    @humanized_changes
  end

  def workflow_action_destroy(changes)
    node_initialise(changes, :destroy)
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:delete, :action)
    @humanized_changes
  end

  def get_target_values(key)
    case key
    when 'ticket', 'problem', 'change', 'release', 'task', 'parent_ticket', 'parent_problem', 'parent_change', 'parent_release'
      I18n.t("breadcrumb.#{key}_singular")
    when 'associated_child_tickets', 'associated_successor_tickets', 'associated_problems', 'associated_tickets', 'associated_changes'
      I18n.t("admin.observer_rules.#{key}")
    when 'asset'
      I18n.t('breadcrumb.ci_assets_singular')
    end
  end

  def get_action_target
    return unless @changes.key?(:target)
    label = get_action_labels(:target)
    action_target = @changes.delete(:target)
    changes = action_target.map { |value| get_target_values(value) }
    get_humanized_changes(:target, label, changes[0], changes[1])
  end

  def action_trans(key, options = {})
    I18n.t("audit_log.workflow.action.#{key}", **options)
  end

  def get_humanized_changes(key, label, old_val, new_val, additional_params = {})
    parsed_old_val = (old_val.is_a?(Array) ? old_val.join(', ') : old_val)
    parsed_new_val = (new_val.is_a?(Array) ? new_val.join(', ') : new_val)
    if old_val.blank?
      options = {label: label, value: parsed_new_val}
      options.merge!(additional_params)
      @humanized_changes[:sub_contents] << action_trans("node.create.#{key}", options)
    elsif new_val.present?
      options = {label: label, old_val: parsed_old_val, new_val: parsed_new_val}
      options.merge!(additional_params)
      @humanized_changes[:sub_contents] << action_trans("node.update.#{key}", options)
    else
      options = {label: label, value: parsed_old_val}
      options.merge!(additional_params)
      @humanized_changes[:sub_contents] << action_trans("node.destroy.#{key}", options)
    end
  end

  def get_catalog_item_labels(action_change)
    old_val, new_val = action_change.map { |val| Array(val) }
    catalog_items = (Workspace.current || Account.current).catalog_items.where(id: old_val + new_val).index_by(&:id)
    [
      old_val.filter_map { |id| catalog_items[id.to_i].try(:name) },
      new_val.filter_map { |id| catalog_items[id.to_i].try(:name) }
    ]
  end

  def get_action_title
    @humanized_changes[:content] = action_trans("#{@operation}.action_title", {action_title: @properties[:node_name]&.strip })
  end

  def get_changes(key, action_change)
    case key
    when :department_id, :add_watcher, :add_itil_watcher, :responder_id, :group_id, :send_email_to_agent, :send_email_to_group, :user_id, :owner_id, :agent_id, :location_id, :status, :source, :workspace_id, :set_requester, :set_request_for, :share_ticket_with, :add_a_cc
      action_change[:name]
    when :add_task
      # "add_task"=>{:title=>[nil, "task_added"]}
      action_change[:title]
    when :trigger_webhook
      # "trigger_webhook"=>{:url=>[nil, "http://url.com"]}
      action_change[:url]
    end
  end

  # rubocop:disable Metrics/AbcSize
  def transform_changes_for_action
    action_changes = @changes.sort_by { |key, _value| key[/\d+/].to_i }.to_h.deep_symbolize_keys
    action_changes.each do |key, action_change|
      string_key = key.to_s.sub(/\d*_/, '')
      key = string_key.to_sym
      label = get_action_labels(key) if !string_key.include?'custom_'
      case key
      when :priority, :impact, :ticket_type, :urgency, :release_type, :risk, :change_type, :notify_before, :due_in, :approval_status
        old_val, new_val = dropdown_array_checker(key, action_change[:id])
        get_humanized_changes(:default_action, label, old_val, new_val)
      when :status, :source, :send_email_to_agent, :send_email_to_group, :responder_id, :group_id, :department_id, :add_watcher, :add_itil_watcher, :add_task, :trigger_webhook, :user_id, :owner_id, :agent_id, :location_id, :workspace_id, :set_requester, :set_request_for, :share_ticket_with
        old_val, new_val = get_changes(key, action_change)
        get_humanized_changes(:default_action, label, old_val, new_val)
      when :send_email_to
        Workflow::BaseSendEmailTransformer.email_options.each do |email_type|
          old_val, new_val = action_change[email_type]
          get_humanized_changes(:default_action, I18n.t("dispatch.send_#{email_type}"), old_val, new_val)
        end
      when :add_tag, :remove_tag
        get_humanized_changes(:default_action, label, action_change[0], action_change[1])
      when :add_a_cc
        if Account.current.er_wf_cc_to?
          old_val, new_val = get_changes(key, action_change)
          get_humanized_changes(:default_action, label, old_val, new_val)
        else
          get_humanized_changes(:default_action, label, action_change[0], action_change[1])
        end
      when :category
        # label differs
        label = get_custom_label(action_change)
        change = action_change[:value]
        get_humanized_changes(:default_action, label, change[0], change[1])
      when :add_note
        # {:operation=>"created", :note_type=>[nil, "private"]}
        get_add_note_changes(label, action_change)
      when :send_approval_mail
        send("get_#{@module_type}_send_approval_to_changes", action_change, label)
      when :send_email_to_requester, :delete_ticket, :mark_as_spam, :skip_notification, :itil_email_to_requester, :set_description
        # "send_email_to_requester"=>{:operation=>"created"}
        get_changes_for_action_without_values(action_change, label)
      when :due_by, :update_ticket_due_by, :end_of_life
        old_val, new_val = action_change
        get_humanized_changes(:default_action, label, old_val, new_val)
      when :generate_document
        old_val, new_val = get_catalog_item_labels(action_change)
        get_humanized_changes(:default_action, label, old_val, new_val)
      when :approval_chain_rule
        get_humanized_changes(:default_action, label, approval_chain_type(action_change[0]), approval_chain_type(action_change[1]))
      else
        # to handle custom fields
        get_custom_field_changes(action_change, key)
      end
    end
  end
  # rubocop:enable Metrics/AbcSize

  def get_custom_field_changes(action_change, key)
    return @humanized_changes[:sub_contents] << action_trans('node.destroy.custom_field', { label: action_change[:field_name] }) if action_change[:field_deleted].present?

    checkbox_hash = { '1' => I18n.t('selected'), '0' => I18n.t('not_selected')}
    label = get_custom_label(action_change)
    old_val, new_val = (key == :custom_checkbox) ? [checkbox_hash[action_change.dig(:value, 0)], checkbox_hash[action_change.dig(:value, 1)]] : action_change[:value]
    get_humanized_changes(:default_action, label, old_val, new_val)
  end

  def get_add_note_changes(label, action_change)
    if action_change[:operation] == 'created'
      note_type = 'private' if action_change.dig(:note_type, 1) == 'private'
      get_note_type_changes(:create, label, note_type)
    elsif action_change[:operation] == 'deleted'
      note_type = 'private' if action_change.dig(:note_type, 0) == 'private'
      get_note_type_changes(:destroy, label, note_type)
    else
      note_type_hash = {'public' => I18n.t('ticket.public_note'), 'private' => I18n.t('ticket.private_note')}
      @humanized_changes[:sub_contents] << action_trans('node.update.note', {label: label, from_note_type: note_type_hash[action_change.dig(:note_type, 0)], to_note_type: note_type_hash[action_change.dig(:note_type, 1)]})
    end
  end

  def get_note_type_changes(action, label, note_type)
    @humanized_changes[:sub_contents] << (note_type.present? ? action_trans("node.#{action}.private_note", {label: label, note_type: I18n.t('ticket.private_note')}) : action_trans("node.#{action}.action_without_values", label: label))
  end

  def get_ticket_send_approval_to_changes(changes, label)
    if Account.current.parallel_approvals?
      request_for_approval_changes(changes, :ticket)
      return
    end
    approved_by_label = get_action_labels(:approved_by)
    if changes.key?(:mail_list)
      old_mail_list, new_mail_list = changes[:mail_list]
      get_send_approval_changes(changes, label, old_mail_list, new_mail_list)
    else
      approved_by_params = get_approved_by_params(approved_by_label, changes[:approval_type])
      get_humanized_changes(:approved_by, label, nil, changes[:approver_list], approved_by_params)
    end
  end

  def get_send_approval_changes(changes, label, old_mail_list, new_mail_list)
    approved_by_label = get_action_labels(:approved_by)
    if !changes.key?(:approval_type)
      get_humanized_changes(:default_action, label, old_mail_list, new_mail_list)
    elsif changes.dig(:approval_type, 0) != changes.dig(:approval_type, 1)
      approved_by_params = get_approved_by_params(approved_by_label, changes[:approval_type])
      return get_humanized_changes(:approval_by_create_and_mail_to, label, old_mail_list, new_mail_list, approved_by_params) if changes.dig(:approval_type, 0).nil?
      get_humanized_changes(:approval_by_and_mail_to, label, old_mail_list, new_mail_list, approved_by_params)
    else
      approved_by_val = approval_type(changes.dig(:approval_type, 0))
      approved_by_params = {approved_by_label: approved_by_label, approved_by_val: approved_by_val}
      get_humanized_changes(:approval_mail_to, label, old_mail_list, new_mail_list, approved_by_params)
    end
  end

  def get_change_send_approval_to_changes(changes, label)
    if Account.current.parallel_approvals?
      request_for_approval_changes(changes, :change)
      return
    end
    approved_by_label = get_action_labels(:approved_by)
    if changes.key?(:mail_list)
      old_mail_list = get_mail_list(changes.dig(:mail_list, 0))
      new_mail_list = get_mail_list(changes.dig(:mail_list, 1))
      get_send_approval_changes(changes, label, old_mail_list, new_mail_list)
    else
      mail_list = get_mail_list(changes[:approver_list])
      approved_by_params = get_approved_by_params(approved_by_label, changes[:approval_type])
      get_humanized_changes(:approved_by, label, nil, mail_list, approved_by_params)
    end
  end

  def get_approved_by_params(approved_by_label, approval_type_hash)
    approved_by_changes = approval_type(approval_type_hash[0]), approval_type(approval_type_hash[1])
    {approved_by_label: approved_by_label, old_approved_by: approved_by_changes[0], new_approved_by: approved_by_changes[1]}
  end

  def get_mail_list(changes_hash)
    return if changes_hash.nil?
    users_list = changes_hash[:user_list]
    cab_group = changes_hash[:cab_name]
    users_list = users_list.is_a?(Array) ? users_list.join(', ') : users_list
    cab_group = cab_group.is_a?(Array) ? cab_group.join(',') : cab_group
    if cab_group.present?
      users_list.present? ? action_trans('node.users_list', {cab_group: cab_group, users: users_list}) : cab_group
    else
      users_list
    end
  end

  def get_changes_for_action_without_values(action, label)
    key = (action[:operation] == 'created') ? 'create' : 'destroy'
    @humanized_changes[:sub_contents] << action_trans("node.#{key}.action_without_values", {label: label})
  end

  def get_action_labels(key)
    if @module_type.eql?(:change) && Itil::ChangeConstants::DEFAULT_EDITABLE_FIELDS.include?(key.to_sym)
      I18n.t('set_field_label_as', custom_field_name: Itil::ChangeField.change_fields_custom_labels[key.to_sym])
    elsif @module_type.eql?(:ticket) && Helpdesk::TicketField.customised_labels_for_default_fields[key]
      I18n.t('set_field_label_as', custom_field_name: Helpdesk::TicketField.customised_labels_for_default_fields[key])
    else
      action_label = (key == :department_id) ? (Account.current.msp_enabled? ? 'dispatch.set_department_msp' : 'dispatch.set_department') : (@module_type == :configitem) ? ASSET_ACTION_LABELS[key] : ACTION_LABELS[key]
      (key == :set_requester) && Account.current.msp_enabled? && (action_label = 'admin.workflow.set_requester_msp')
      I18n.t(action_label)
    end
  end

  def get_custom_label(action_change)
    field_name = action_change[:field_name]
    trans_label = MS_WORKFLOW_SETTER[action_change[:setter]] if action_change[:setter]
    if action_change[:setter].present? && trans_label
      I18n.t(trans_label, custom_field_name: RailsFullSanitizer.sanitize(field_name))
    else
      I18n.t('set_field_label_as', custom_field_name: RailsFullSanitizer.sanitize(field_name))
    end
  end

  def approval_chain_type(val)
    return nil if val.nil?
    config_type_name = ::Approval::Record::Base::APPROVAL_TYPE_KEY_BY_ID[val.to_i].to_s
    I18n.t("js_translations.workflows.approval_chain_rules.#{config_type_name}")
  end
end
