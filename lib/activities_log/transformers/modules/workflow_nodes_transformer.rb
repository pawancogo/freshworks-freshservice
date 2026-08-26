module ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer
  # frozen_string_literal: true
  INPUT_DATA = 'Input Data'
  def node_initialise(changes, operation)
    @humanized_changes = {}
    @changes = changes.dig(:content, :changes)
    @properties = changes.dig(:content, :properties)
    @module_type = changes.dig(:content, :properties, :module_type).to_sym
    @workflow_module_type = @module_type
    # for task automator setting the module type based on the target type
    target_type = @changes.delete(:target_type)&.to_sym
    module_mapper = {parent_ticket: :ticket, parent_problem: :problem, parent_change: :change, parent_release: :release}
    @module_type = module_mapper[target_type] if @module_type == :ittask && target_type != :task
    @operation = operation
  end

  def dropdown_array_checker(field_name, field_value, field_type = nil)
    return if field_value.nil?
    field_value.is_a?(Array) ? field_value.map { |value| get_dropdown_values(field_name, value, field_type) } : get_dropdown_values(field_name, field_value, field_type)
  end

  def get_dropdown_values(field_name, field_value, field_type = nil)
    return if field_value.nil?
    return field_value if dropdown_value_passthrough_raw_string?(field_value)
    return fetch_translated_key(field_name) if field_value == '--'
    resolved =
      case field_name
      when :priority, :impact
        send("get_#{field_name}_for_module", field_value, field_type)
      when :ticket_type, :release_type, :change_type
        get_type_for_module(field_value, field_type)
      when :urgency
        TicketConstants.urgency_list[field_value.to_i]
      when :approval_status
        I18n.t("itil.ticket.approvals.#{Itil::Approval::APPROVAL_NAMES_BY_KEY[field_value.to_i]}")
      when :risk, :notify_before, :due_in, :customer_feedback
        send("get_#{field_name}_hash", field_value.to_i)
      when :author_type
        Cmdb::CmdbHelper::AUTHORS_LABEL[field_value]
      when :major_incident_type
        major_incident_field = Account.current.ticket_fields_from_cache.detect { |field| field.name.eql?("#{field_name}_#{Account.current.id}") }
        major_incident_field.picklist_values.detect { |picklist_val| picklist_val.id == field_value.to_i }.value
      when :requested_item_stage
        Catalog::RequestedItem.all_stage_labels_by_name[field_value].to_s
      end
    return field_value if resolved.blank? && Account.current.er_wf_reader_audit_log? && field_value.is_a?(String) && field_value.present?
    resolved
  end

  # Subflow: historical passthrough. Reader audit: same behaviour for R*/field-api tokens (aligned with condition multilevel_label handling).
  def dropdown_value_passthrough_raw_string?(field_value)
    return false unless field_value.is_a?(String) && field_value.present?
    return true if Account.current.er_subflow_list? && (field_value.include?(INPUT_DATA) || field_value.include?('.'))
    if Account.current.er_wf_reader_audit_log? && (
      field_value.match?(/\AR\d+/i) ||
        (field_value.match?(/\A[a-z][a-z0-9_]*\z/i) && !field_value.match?(/\A\d+\z/))
    )
      return true
    end
    false
  end

  def fetch_translated_key(field_name)
    case field_name
    when :priority, :impact, :urgency, :approval_status, :customer_feedback, :release_type, :risk, :major_incident_type, :requested_item_stage
      I18n.t('any_val.any')
    when :ticket_type
      I18n.t('any_val.any_ticket_type')
    when :change_type
      I18n.t('admin.observer_rule.any_change_type')
    end
  end

  def get_risk_hash(key)
    Account.current.change_fields_rename? ? Itil::ChangeConstants.risk_name(key) : I18n.t(Itil::ChangeConstants::RISK_NAMES_BY_KEY[key])
  end

  def get_notify_before_hash(key)
    I18n.t(Itil::ItTask::NOTIFY_TIME_KEY[key])
  end

  def get_due_in_hash(key)
    Helpdesk::SlaDetail::RESOLUTIONTIME_NAMES_BY_KEY[key]
  end

  def get_customer_feedback_hash(key)
    Hash[Survey.survey_names][key]
  end

  def approval_type(key)
    return I18n.t('none') if key.nil?
    Itil::Approval.translate_approval_type_name(key.to_i)
  end

  def get_type_for_module(field_value, type = nil)
    type = type || @module_type
    case type
    when :ticket
      I18n.t(field_value.gsub(' ', '_').downcase)
    when :release, :ittask
      I18n.t(Itil::ReleaseConstants::TYPE_NAMES_BY_KEY[field_value.to_i])
    when :change
      Account.current.change_fields_rename? ? Itil::ChangeTypeUtils.change_type_name(field_value.to_i) : I18n.t(Hash[Itil::ChangeConstants::ALL_TYPES.map { |i| [i[2], i[0]] }][field_value.to_i])
    end
  end

  def get_priority_for_module(field_value, type = nil)
    type = type || @module_type
    case type
    when :ticket
      TicketConstants.priority_list[field_value.to_i]
    when :problem, :release, :change
      I18n.t(Itil.const_get("#{type.capitalize}Constants::PRIORITY_NAMES_BY_KEY")[field_value.to_i])
    when :ittask
      I18n.t(Itil::ReleaseConstants::PRIORITY_NAMES_BY_KEY[field_value.to_i])
    end
  end

  def get_impact_for_module(field_value, type = nil)
    type = type || @module_type
    case type
    when :ticket
      TicketConstants.impact_list[field_value.to_i]
    when :change
      Account.current.change_fields_rename? ? Itil::ChangeConstants.impact_name(field_value.to_i) : I18n.t(Itil::ChangeConstants::IMPACT_NAMES_BY_KEY[field_value.to_i])
    when :problem
      I18n.t(Itil.const_get("#{type.capitalize}Constants::IMPACT_NAMES_BY_KEY")[field_value.to_i])
    when :configitem
      I18n.t(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[field_value.to_i])
    end
  end

  def get_linkage_info(action, node_type)
    prev_node_hash = @properties[:prev_node] || {}
    next_node_hash = @properties[:next_node] || {}
    node_name = @properties[:node_name]&.strip
    return if prev_node_hash.blank? && action == :create
    current_node_type = node_type
    branch = @properties[:wf_node_deleted_branch]
    prev_node_type = prev_node_hash[:node_type]
    prev_node_name = prev_node_hash[:name]&.strip if prev_node_hash.present?
    prev_linked_to = prev_node_hash[:linked_to]
    return unless prev_node_type.to_s != 'reader'
    if action == :delete
      get_prev_node_linkage_on_delete(branch, current_node_type, node_name, prev_node_type, prev_node_name, prev_linked_to)
      get_next_node_linkage_on_delete(next_node_hash, prev_node_type, prev_node_name, prev_linked_to) if prev_node_hash.present? && next_node_hash.present?
    else
      get_prev_node_linkage_on_create(current_node_type, prev_node_type, prev_node_name, prev_linked_to)
    end
  end

  def get_next_node_linkage_on_create(current_node_type)
    next_node_hash = @properties[:next_node]
    return if next_node_hash.blank?
    # for create case, if special node added between nodes.Need to display Approved branch links to next node
    additional_config = @properties[:additional_config]
    is_special_node = true if current_node_type == :action && additional_config.present? && additional_config[:type] == 1
    node_type = get_node_type(current_node_type)
    next_node_type = next_node_hash[:node_type]
    next_node_name = next_node_hash[:name].strip
    next_node_linked_to = next_node_hash[:linked_to]
    next_node_type_trans = get_node_type(next_node_type)
    options = { node_type: node_type, next_node_type: next_node_type_trans, next_node_name: next_node_name}
    if current_node_type == :condition || is_special_node
      unless next_node_type.to_s == 'reader' && !Account.current.er_wf_reader_audit_log?
        branch_name = get_branch_name(current_node_type, next_node_linked_to)
        options.merge!({branch_name: branch_name})
        @humanized_changes[:sub_contents] << trans('linkage.create.node_with_branch', options)
      end
    else
      @humanized_changes[:sub_contents] << trans('linkage.create.node_without_branch', options)
    end
  end

  def get_prev_node_linkage_on_create(current_node_type, prev_node_type, prev_node_name, prev_linked_to)
    node_type = get_node_type(current_node_type)
    prev_node_type_trans = get_node_type(prev_node_type)
    options = { node_type: node_type, prev_node_type: prev_node_type_trans, prev_node_name: prev_node_name}
    if prev_linked_to.present?
      prev_branch_name = get_branch_name(prev_node_type, prev_linked_to)
      options.merge!({prev_branch_name: prev_branch_name })
      @humanized_changes[:sub_contents] << trans('linkage.create.prev_node_with_branch', options)
    else
      @humanized_changes[:sub_contents] << trans('linkage.create.prev_node_without_branch', options)
    end
  end

  def get_prev_node_linkage_on_delete(branch, current_node_type, node_name, prev_node_type, prev_node_name, prev_linked_to)
    node_type = get_node_type(current_node_type)
    @humanized_changes[:content] = @humanized_changes[:content] || []
    if branch.present?
      branch_name = get_branch_name(current_node_type, branch)
      options = { node_type: node_type, node_name: node_name, branch_name: branch_name}
      @humanized_changes[:content] << trans('linkage.delete.node_with_branch', options)
    elsif @properties[:prev_node].blank?
      options = { node_type: node_type, node_name: node_name}
      @humanized_changes[:content] << trans('linkage.delete.node_without_branch', options)
    else
      prev_node_type_trans = get_node_type(prev_node_type)
      options = { node_type: node_type, node_name: node_name, prev_node_type: prev_node_type_trans, prev_node_name: prev_node_name}
      if prev_linked_to.present?
        prev_branch_name = get_branch_name(prev_node_type, prev_linked_to)
        options.merge!({prev_branch_name: prev_branch_name })
        @humanized_changes[:content] << trans('linkage.delete.prev_node_with_branch', options)
      else
        @humanized_changes[:content] << trans('linkage.delete.prev_node_without_branch', options)
      end
    end
  end

  def get_next_node_linkage_on_delete(next_node_hash, prev_node_type, prev_node_name, prev_linked_to)
    next_node_type = next_node_hash[:node_type]
    next_node_name = next_node_hash[:name].strip
    next_node_type_trans = get_node_type(next_node_type)
    prev_node_type_trans = get_node_type(prev_node_type)
    prev_branch_name = get_branch_name(prev_node_type, prev_linked_to) if prev_linked_to.present?
    options = {prev_node_type: prev_node_type_trans, prev_node_name: prev_node_name, next_node_type: next_node_type_trans, next_node_name: next_node_name}
    @humanized_changes[:sub_contents] = @humanized_changes[:sub_contents] || []
    if prev_linked_to.present?
      options.merge!({prev_branch_name: prev_branch_name})
      @humanized_changes[:sub_contents] << trans('linkage.delete.link_prev_branch', options)
    else
      @humanized_changes[:sub_contents] << trans('linkage.delete.link_no_branch', options)
    end
  end

  def get_branch_name(node_type, branch)
    condition_branch_hash = {1 => I18n.t('plain_yes'), 0 => I18n.t('plain_no')}
    special_node_branch_hash = {1 => I18n.t('itil.ticket.approvals.approved'), 2 => I18n.t('itil.ticket.approvals.rejected')}
    if node_type.to_s == 'condition'
      condition_branch_hash[branch]
    else
      special_node_branch_hash[branch]
    end
  end

  def get_node_type(node_type)
    return if node_type.nil?
    I18n.t("audit_log.workflow.linkage.#{node_type}")
  end

  def trans(key, options = {})
    I18n.t("audit_log.workflow.#{key}", **options)
  end

  def get_node_name(node_name, node_type)
    return if node_name.nil?
    old_node_name = node_name[0].strip if node_name[0].present?
    new_node_name = node_name[1].strip if node_name[1].present?
    @humanized_changes[:sub_contents] << (old_node_name.blank? ? safe_send("#{node_type}_trans", 'create.' << "#{node_type}_name", {value: new_node_name}) : safe_send("#{node_type}_trans", 'update.' << "#{node_type}_name", {old_val: old_node_name, new_val: new_node_name}))
  end

  def get_node_description(node_description, node_type)
    return if node_description.nil?
    old_node_description = node_description[0].strip if node_description[0].present?
    new_node_description = node_description[1].strip if node_description[1].present?
    @humanized_changes[:sub_contents] << (old_node_description.blank? ? safe_send("#{node_type}_trans", 'create.' << "#{node_type}_description", {value: new_node_description}) : safe_send("#{node_type}_trans", 'update.' << "#{node_type}_description", {old_val: old_node_description, new_val: new_node_description}))
  end
end
