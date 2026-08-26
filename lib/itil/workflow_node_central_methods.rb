# frozen_string_literal: true
module Itil::WorkflowNodeCentralMethods
  WF_NODE_TYPES = [:event, :condition, :action, :parser, :webrequest, :expression, :timer, :orchestration, :reader, :subflow, :subflow_def, :loop_block]
  NODE_TYPES_EXCEPT_EVENT = [:condition, :action, :parser, :webrequest, :expression, :timer, :orchestration, :reader, :subflow, :loop_block]
  MS_MODULE_COL = {ticket: :prefered_ff_col , change: :column_name, configitem: :name}
  INPUT_DATA = 'Input Data'
  SUBFLOW_LABEL_REGEX = /\AS\d+\z/
  SUBFLOW_MULTILEVEL_LABEL_REGEX = /\AS\d+\..+\z/

  def collect_model_changes_v2
    super()
    wf_node_type = node_type(wf_node)
    @central_changes[:payload_type] = wf_node_type
    @central_changes[:module_type] = workflow&.module_type
    @central_changes[:generated_parser_output] = @generated_parser_output if wf_node_type == :parser
    @central_changes = @central_changes.deep_symbolize_keys
  end

  def get_data_source_for_loop(subflow_definition)
    return nil unless subflow_definition.wf_node == Workflow::SubflowDef::TYPES[:for_loop]
    loop_data = subflow_definition.loop_data.with_indifferent_access
    if loop_data[:multilevel_label] != ""
      loop_data[:multilevel_label]
    else
      loop_data[:text]
    end
  end

  def collect_loop_properties(params)
    subflow_definition = @loop_workflow.subflow_defs.first
    loop_data = subflow_definition.loop_data.with_indifferent_access
    description_changes = []
    if params[:central_operation] == :create
      description_changes = [nil, @loop_workflow.description]
    elsif params[:central_operation] == :update && instance_variable_get(:@updated_description)
      description_changes = [@loop_workflow.description, instance_variable_get(:@updated_description)]
    end
    @central_changes[:workflow_changes] = { description: description_changes } unless description_changes.empty?
    params[:central_properties][:loop_block] = {
      type: Workflow::SubflowDef::TYPES.invert[subflow_definition.wf_node].to_s,
      data_source: get_data_source_for_loop(subflow_definition),
      interval: loop_data[:interval],
      attempts: loop_data[:attempts]
    }
  end

  def collect_properties_v2
    params = super
    wf_node_type = node_type(wf_node)
    params[:central_operation] = @operation if defined?(@operation)
    params[:payload_type] = "workflow_#{wf_node_type}_#{params[:central_operation]}"
    if wf_node_type == :event && @destroyed_in_sb_draft != true
      # @workflow initialized during sandbox sync has old workflow info. So, it is loaded again
      load_workflow(workflow_id)
      collect_event_properties(params)
    elsif wf_node_type == :subflow_def
      load_workflow(workflow_id)
      load_dependent_workflow(wf_node_type)
      params[:central_properties][:workflow_id] = @parent_workflow.id if @workflow.loop_block? && params[:central_operation] == :update
    elsif NODE_TYPES_EXCEPT_EVENT.include?(wf_node_type) && @destroyed_in_sb_draft != true
      # @workflow initialized during sandbox sync has old workflow info. So, it is loaded again
      load_workflow(workflow_id || @workflow.id)
      load_dependent_workflow(wf_node_type) if @parent_workflow.nil?
      collect_loop_properties(params) if params[:central_operation] != :destroy && wf_node_type == :loop_block
      collect_node_properties(params)
    end
    params[:central_properties][:module_id] = @workflow.module_id
    params[:central_properties][:module_type] = @workflow.module_type
    collect_properties_active_or_inactive_wf(params, wf_node_type) if active_or_inactive_workflow_update?
    params
  end

  def collect_properties_active_or_inactive_wf(params, wf_node_type)
    params[:payload_type] = 'workflow_active_node_update' # have overridden the payload_type for active workflow
    params[:central_properties][:workflow_name] = (@workflow_name.presence || @workflow.name) # @workflow_name is set, if the workflow is archived
    params[:central_properties][:node_type] = wf_node_type
    params[:central_properties][:sandbox_sync] = true if @sync_from_sandbox
  end

  def active_or_inactive_workflow_update?
    return @active_or_inactive_wf_updated if @sync_from_sandbox
    current_wf_active_or_inactive
  end

  def current_wf_active_or_inactive
    workflow_status = workflow&.status
    workflow_status == Workflow::STATES[:active] || workflow_status == Workflow::STATES[:inactive]
  end

  def node_type(curr_node)
    Workflow::WORKFLOW_CONSTANTS.each do |key, val_range|
      return key if val_range.cover? curr_node.to_i
    end
    :subflow_def if Workflow::SubflowDef::TYPES.value?(curr_node.to_i)
  end

  def load_workflow(workflow_id)
    # In sandbox cases, we need to log changes in prod for workflows which is changed from active to archive in sb
    @workflow ||= Account.current.workflows.find_by(id: workflow_id)
  end

  def load_dependent_workflow(wf_node_type)
    @loop_workflow = node_mapping.workflow if wf_node_type == :loop_block
    @parent_workflow = Workflow::WorkflowNodeMapping.includes(node: :workflow).find_by(subflow_id: workflow_id, account_id: Account.current.id).node.workflow if @workflow.loop_block?
  end

  # sandbox related changes starts here

  def trigger_sb_central_changes(audit_removed_event_node_ids, old_event_flows, hidden_events, workflow, workflow_operation)
    # for event, dont log flow changes.For node, dont log wf_event_id changes.Also dont log hidden event changes
    # Also dont log if the node type not in event, action or condition
    wf_node_type = node_type(wf_node)
    return if (@operation != :destroy && !(@model_changes.key?(:data) || @model_changes.key?(:label))) || (wf_node_type == :event && invisible?) || (WF_NODE_TYPES.exclude?(wf_node_type))
    collect_model_changes_v2 if @operation != :destroy
    @sync_from_sandbox = true
    @audit_removed_event_node_ids = audit_removed_event_node_ids
    @old_event_flows = old_event_flows
    @hidden_events = hidden_events
    # For the node if the associated event is deleted,cant fetch workflow details so got from pre_sync
    @workflow = workflow
    # check whether the wf which was active or inactive in prod, is updated in sandbox
    @active_or_inactive_wf_updated = active_or_inactive_wf_updated?
    # To get only the changed node data, if the draft version of workflow is created in prod
    modify_payload_for_draft_create(wf_node_type) if @operation == :create && workflow_operation == :added
    params = collect_properties_v2
    push_to_central_v2(params)
  end

  def active_or_inactive_wf_updated?
    workflow_model_changes = (@workflow.model_changes || {}).symbolize_keys
    return current_wf_active_or_inactive if workflow_model_changes[:status].nil?
    old_workflow_status = workflow_model_changes.dig(:status, 0)
    new_workflow_status = workflow_model_changes.dig(:status, 1)
    @workflow_name = workflow_model_changes.dig(:name, 0) if new_workflow_status == Workflow::STATES[:archive]
    [Workflow::STATES[:active], Workflow::STATES[:inactive]].include?(old_workflow_status) && [Workflow::STATES[:active], Workflow::STATES[:inactive], Workflow::STATES[:archive]].include?(new_workflow_status)
  end

  def trigger_sb_central_changes_on_destroy(parent_workflow, workflow_id)
    wf_node_type = node_type(wf_node)
    return if (wf_node_type == :event && invisible?) || (WF_NODE_TYPES.exclude?(wf_node_type))
    @workflow = parent_workflow
    @destroyed_in_sb_draft = true
    @sync_from_sandbox = true
    params = collect_properties_v2
    params[:central_properties][:workflow_id] = workflow_id
    push_to_central_v2(params)
  end

  def modify_payload_for_draft_create(wf_node_type)
    parent_id = @workflow.parent_id
    return if parent_id.nil?
    parent_workflow = account.workflows.find_by(id: parent_id)
    return if parent_workflow.blank?
    if wf_node_type == :event
      parent_node = parent_workflow.events.find_by(wf_node: wf_node)
      return if parent_node&.invisible?
    elsif wf_node_type == :subflow_def
      parent_node = parent_workflow.subflow_defs.find_by(wf_node: wf_node)
    elsif NODE_TYPES_EXCEPT_EVENT.include?(wf_node_type)
      parent_node = parent_workflow.nodes.find_by(wf_node: wf_node)
    end
    return if parent_node.nil?
    # rubocop:disable all
    @central_changes[:data][0] = wf_node_type == :subflow_def ? { input_data: parent_node.input_data, output_data: parent_node.output_data } : parent_node.data
    # rubocop:enable all
    @central_changes[:label][0] = parent_node.label
    @operation = :update
  end

  def sb_get_prev_key_linked_to(node)
    @old_event_flows.each do |_id, flow|
      prev_key, linked_to = get_prev_key(node, flow)
      return prev_key, linked_to if prev_key.present?
    end
    return
  end

  def sb_get_next_node(node_id, linked_to)
    wf_event = @workflow.events.detect { |event| event.flow.key?(node_id) }
    # if the node deleted is last node in workflow, then next node will be nil
    # Deleting 40003 node. old_event_flow = {1=> 40002, 40002 => 40003}, new_event_flow = {1=> 40002}
    return unless wf_event.present?
    linked_to ? wf_event.flow.dig(node_id, linked_to) : wf_event.flow[node_id]
  end

  def collect_sb_prev_next_node_on_destroy(params)
    prev_node, linked_to = sb_get_prev_key_linked_to(wf_node)
    audit_linked_to = linked_to
    return if prev_node.nil?
    prev_node_type = node_type(prev_node)
    # for leaf node in hidden event delete, get prev of prev node
    # Deleting 40003 node, here 2 is the hidden event and 40002 is the special_node
    # old_event_flow = {2=> {1=> 40003}}, other_old_flows = {1 => 40002, 40002 => 2}, new_event_flow = {}, other_new_flows = {1 => 40002}
    # Here we have to display as, deleted action "node_name" linked to approval branch of action "special_node_name"
    prev_node, linked_to = sb_get_prev_key_linked_to(prev_node) if prev_node_type == :event && @hidden_events.include?(prev_node) && @audit_removed_event_node_ids.include?(prev_node)
    return if @audit_removed_event_node_ids.include?(prev_node)
    next_node = sb_get_next_node(prev_node, linked_to)
    # if leaf node is deleted and node before leaf node is converted to a special node and new nodes are added to it. Then next node will point to hidden event, So next_node is set to nil
    # old_event_flow = {1=> 40001, 40001 => 40002}, new_event_flow = {1=> 40001, 40001 => 2} other_events_flow = {2=> {1=>40003, 2 => 40004}}
    if node_type(next_node) == :event && next_node.present?
      next_wf_event = get_adj_event_info(next_node)
      next_node = nil if next_wf_event&.invisible?
    end
    add_prev_next_info_to_params(params, prev_node, audit_linked_to, next_node)
  end

  def collect_sb_prev_next_node_on_create(params)
    prev_node, linked_to = get_prev_key(wf_node, event.flow)
    # if wf_node type is condition or special node then dont display next node, as it has 2 branches
    next_node = event.flow[wf_node] if node_type(wf_node) == :action && additional_config.blank?
    add_prev_next_info_to_params(params, prev_node, linked_to, next_node) if prev_node.present?
  end

  # sandbox related changes ends here

  def push_to_central_v2?
    # not to push events for other than action/condition nodes. not to push workflow version create events to central
    return if NODE_TYPES_EXCEPT_EVENT.exclude?(node_type(wf_node)) || event.instance_variable_get(:@dont_audit_draft) || (Account.current.er_subflows? && @dont_audit_draft)
    if destroyed?
      # if leaf node of hidden event deleted then log it
      return true if defined?(@audit_node_delete)
      # In bulk_event_delete and hidden event delete dont log the node deletions
      return if Account.current.er_subflows? ? flow_root.destroyed? : event.destroyed?
      if (Account.current.er_subflows? && flow_root.model_changes.present?) || event.model_changes.present?
        event_model_change = Account.current.er_subflows? ? flow_root.model_changes : event.model_changes
        old_event_flow = event_model_change.dig(:flow, 0)
        prev_node_id, _linked_to = get_prev_key(wf_node, old_event_flow)
        # Deleting 40002 node in first 2 cases
        # case 1: if the action node is leaf node of condition, then old_event_flow = {1=>20001, 20001=>{1=>40002}} and new_event_flow = {1=>20001}
        # Here we have to log as deleted 40002 node linked to Yes branch of condition <condition_name>
        # case 2: if the action node deleted is present in hidden event branch, then old_event_flow = {2=>{1=>40002, 2=>40003}} and new_event_flow = {2=>{2=>40003}}
        # Here we have to log as deleted 40002 node linked to Approved branch of action <special_node_name>
        # case 3: for condition yes/no branch delete, dont log the other nodes deletion in branch
        # old_event_flow = {1=>20001, 20001=>{1=>40002, 2=> 40004}} and new_event_flow = {1=>40004}
        # Here we have to log as deleted 20001 node and corresponding yes branch
        # So checked whether the prev_node_id is present in db
        return check_prev_node_present(prev_node_id)
      end
    end
    true
  end

  def check_prev_node_present(prev_node_id)
    prev_node_type = node_type(prev_node_id)
    if prev_node_type == :event
      workflow.events.exists?(wf_node: prev_node_id)
    elsif Account.current.er_subflows? && prev_node_type == :subflow_def
      workflow.subflow_defs.exists?(wf_node: prev_node_id)
    else
      workflow.nodes.exists?(wf_node: prev_node_id)
    end
  end

  def collect_node_properties(params)
    params[:central_properties][:workflow_id] = @workflow.loop_block? ? @parent_workflow.id : @workflow.id
    return unless params[:central_operation] == :destroy || params[:central_operation] == :create
    if @sync_from_sandbox
      send("collect_sb_prev_next_node_on_#{params[:central_operation]}", params)
    else
      collect_prev_next_node_for_node(params) unless @workflow.loop_block? && instance_variable_get(:@audit_prev_next_disabled)
    end
  end

  def collect_event_properties(params)
    return send("collect_sb_prev_next_node_on_#{params[:central_operation]}", params) if @sync_from_sandbox && params[:central_operation] == :destroy
    collect_prev_next_node_for_event(params) if params[:central_operation] == :destroy || params[:central_operation] == :create
  end

  def collect_prev_next_node_for_node(params)
    old_event_flow, new_event_flow = get_event_flow
    # deleting 40005 in all below cases
    # case 1: manually deleting a node, display the prev and next node info.{1: 40001 ,40001: 40005, 40005: 40006}
    # case 2: leaf node of hidden event delete, display the prev special node and corresponding branch.{2:{1: 40005}}
    # case 3: If a node is only node in approval/rejected branch and both branches present, display the prev special node and branch details.{2:{1: 40001, 2: 40005}}
    # case 4: If a node is first node in approval/rejected branch or yes/no branch, display the prev special node and branch details, also next node info {2:{1: 40004, 2: 40005}, 40004: 40007, 40005: 40006}
    if destroyed?
      # For leaf node in hidden event, linked_to is got from hidden_event.flow
      prev_node, current_node_linked_to = get_prev_key(wf_node, old_event_flow)
      # for leaf node in hidden event, the hidden event gets deleted and prev_stage gets altered. So prev_node_id is got from controller
      prev_node = flow_root.audit_prev_node_id if flow_root.audit_prev_node_id
      next_node = current_node_linked_to ? new_event_flow.dig(prev_node, current_node_linked_to) : new_event_flow[prev_node]
      # @audit_deleted_branch will be set if we delete a condition/special node which has both branches
      params[:central_properties][:wf_node_deleted_branch] = @audit_deleted_branch if defined?(@audit_deleted_branch)
    else
      prev_node, current_node_linked_to = get_prev_key(wf_node, new_event_flow)
      next_node = current_node_linked_to ? old_event_flow.dig(prev_node, current_node_linked_to) : old_event_flow[prev_node]
      next_node_linked_to = get_next_node_linkage_info(new_event_flow, next_node) if next_node.present?
    end
    add_prev_next_info_to_params(params, prev_node, current_node_linked_to, next_node, next_node_linked_to) if prev_node.present?
  end

  def get_next_node_linkage_info(new_event_flow, next_node)
    wf_node_type = node_type(wf_node)
    if wf_node_type == :condition
      new_event_flow[wf_node]&.key(next_node)
    elsif wf_node_type == :action && additional_config.present? && Workflow::WfBase::SPECIAL_NODE_TYPES_BY_VALUE.invert[additional_config[:type]] == 'approval'
      hidden_event_id = new_event_flow[wf_node]
      hidden_event_flow = @workflow.events.where(wf_node: hidden_event_id).pluck(:flow).first
      hidden_event_flow[hidden_event_id]&.key(next_node)
    end
  end

  def collect_prev_next_node_for_event(params)
    return if main_event?
    # audit_prev_node_id is set, if the event is deleted manually
    if audit_prev_node_id.present?
      prev_node = audit_prev_node_id.to_i
      # if event deleted is leaf, cant fetch how it is linked to prev node, so got from controller
      linked_to = @audit_linked_to
    else
      # if a new event is added, all the other wf_events flow are searched to find the prev node
      prev_node = search_prev_node_in_all_events(wf_node)
    end
    next_node = flow[wf_node] if flow.present?
    add_prev_next_info_to_params(params, prev_node, linked_to, next_node) if prev_node.present?
  end

  def get_event_flow
    if Account.current.er_subflows? && subflow_def&.model_changes&.present?
      event_model_change = subflow_def.model_changes
      old_event_flow = event_model_change.dig(:flow, 0) || {}
      new_event_flow = event_model_change.dig(:flow, 1) || {}
    elsif event&.model_changes&.present?
      event_model_change = event.model_changes
      old_event_flow = event_model_change.dig(:flow, 0) || {}
      new_event_flow = event_model_change.dig(:flow, 1) || {}
    else
      # If hidden event is deleted then event.model_changes = nil, so got the flow from the event
      old_event_flow = Account.current.er_subflows? ? flow_root.flow : event.flow
      new_event_flow = {}
    end
    return old_event_flow, new_event_flow
  end

  def add_prev_next_info_to_params(params, prev_node, current_node_linked_to, next_node, next_node_linked_to = nil)
    prev_node_info = get_adj_node_label(prev_node, :prev)
    prev_node_info[:linked_to] = current_node_linked_to if current_node_linked_to && prev_node_info.present?
    params[:central_properties][:prev_node] = prev_node_info
    next_node_info = get_adj_node_label(next_node, :next)
    next_node_info[:linked_to] = next_node_linked_to if next_node_linked_to && next_node_info.present?
    params[:central_properties][:next_node] = next_node_info
  end

  def get_prev_key(wf_node, event_flow = {})
    event_flow.each do |key, val|
      return key, val.key(wf_node) if val.is_a?(Hash) && val.key(wf_node)
      return key, nil if val == wf_node
    end
    nil
  end

  def get_adj_node_label(adj_node_id, node_pos)
    adj_node_info = {}
    adj_node_type = node_type(adj_node_id)
    if NODE_TYPES_EXCEPT_EVENT.include?(adj_node_type)
      adj_node_info[:id] = adj_node_id
      adj_node_info[:name] = get_node_name(adj_node_id)
      adj_node_info[:node_type] = adj_node_type
    elsif adj_node_type == :event
      adj_node_info = get_adj_event_label(adj_node_id, node_pos)
    end
    adj_node_info
  end

  def set_composite_workflow(workflow)
    @composite_workflow = Workflow::ModuleFactory.get_composite_workflow(workflow) if @composite_workflow.nil?
  end

  def get_node_name(adj_node_id)
    @workflow.nodes.find_by(wf_node: adj_node_id).label
  end

  def get_adj_event_info(adj_node_id)
    @workflow.events.detect { |event| event.wf_node == adj_node_id }
  end

  def search_prev_node_in_all_events(adj_node_id)
    if Account.current.er_subflows?
      set_composite_workflow(@workflow)
      # fetch event which has adj_node_id as value in its flow
      prev_event = @composite_workflow.blocks.detect { |event| event.flow.key(adj_node_id) }
    else
      prev_event = @workflow.events.detect { |event| event.flow.key(adj_node_id) }
    end
    prev_event.flow.key(adj_node_id) if prev_event.present?
  end

  def get_adj_event_label(adj_node_id, node_pos)
    adj_node_info = {}
    adj_event = get_adj_event_info(adj_node_id)
    # If the prev node is a hidden event, corresponding special node info is set as prev_node_info
    if node_pos == :prev && adj_event&.invisible?
      # not to capture prev_node_info if prev_node is orchestration
      return adj_node_info if adj_event&.additional_config[:type].present? && Workflow::WfBase::SPECIAL_NODE_TYPES_BY_VALUE.invert[adj_event.additional_config[:type]] == 'orchestration'
      prev_of_prev_node_id = search_prev_node_in_all_events(adj_node_id)
      adj_node_info[:name] = get_node_name(prev_of_prev_node_id)
      adj_node_info[:id] = prev_of_prev_node_id
      adj_node_info[:node_type] = :action
    else
      adj_node_info[:id] = adj_node_id
      adj_node_info[:name] = adj_event&.label
      adj_node_info[:node_type] = :event
    end
    adj_node_info
  end

  def parse_model_changes(_changes)
    Sharding.run_on_replica do
      filtered_changes = {}
      model_changes = {}
      @module_type = _changes[:module_type].to_sym
      return unless [:ticket, :problem, :change, :release, :configitem, :ittask, :applicationuser].include?@module_type
      node_changes = _changes[:data]
      old_name, new_name = _changes[:label]
      filtered_changes[:name] = [old_name, new_name] if old_name.to_s.strip != new_name.to_s.strip
      filtered_changes[:workflow_changes] = _changes[:workflow_changes] if _changes[:workflow_changes].present?
      return filtered_changes unless node_changes.present?
      payload_type = _changes[:payload_type]
      node_changes = {generated_parser_output: _changes[:generated_parser_output], node_changes: node_changes} if payload_type == 'parser'
      model_changes = safe_send("build_#{payload_type}_changes", node_changes) if NODE_TYPES_EXCEPT_EVENT.include?(payload_type.to_sym)
      filtered_changes.merge!(model_changes) if model_changes
      filtered_changes
    end
  end

  def compare_fields_by_position(old_fields, new_fields)
    position = 1
    changes_hash = {}
    while !old_fields.empty? && !new_fields.empty?
      # for all the fields, field name is compared if it matches then corresponding values are compared.
      # for the custom_nested_field and category field, field name = 'set_nested_fields'.So the category name is also checked here
      field_hash =
        if (old_fields.dig(0, :name) != new_fields.dig(0, :name)) ||
            (old_fields.dig(0, :name) == 'set_nested_fields' &&
             old_fields.dig(0, :category_name) != new_fields.dig(0, :category_name))
          compare_field_values(old_fields.shift, {}, position)
        else
          compare_field_values(old_fields.shift, new_fields.shift, position)
        end
      if field_hash.present?
        changes_hash.merge!(field_hash)
        position += 1
      end
    end
    # if fields are deleted at end
    changes_hash.merge!(get_remaining_fields(old_fields, :old, position))
    # if fields are added at end
    changes_hash.merge!(get_remaining_fields(new_fields, :new, position))
    changes_hash
  end

  def get_remaining_fields(fields, fields_type, position)
    changes_hash = {}
    fields.each do |field|
      field_hash = (fields_type == :old) ? compare_field_values(field, {}, position) : compare_field_values({}, field, position)
      changes_hash.merge!(field_hash)
      position += 1
    end
    changes_hash
  end

  def get_columns_to_fetch(table_name)
    case table_name
    when 'users', 'technicians'
      'id, name, string_uc02'
    when 'ci_types'
      'id, label as name'
    when 'requester_groups'
      'id, name'
    when 'workspaces'
      'display_id, name'
    else
      'id, name'
    end
  end

  def get_status_for_module(field_value, type = nil)
    return if field_value.nil?
    return field_value if Account.current.er_subflow_list? && field_value.is_a?(String) && (field_value.include?(INPUT_DATA) || field_value.include?('.'))
    return I18n.t('any_val.any_status') if field_value == '--'
    type = type || @module_type
    case type
    when :ticket
      Helpdesk::TicketStatus.status_names_by_key(Account.current)[field_value.to_i]
    when :ittask
      wf_node_type = node_type(wf_node)
      @workflow_id ||= workflow_id
      @parent_mod_id ||= load_workflow(@workflow_id).additional_config[:task_parent_id]
      Task::Status.fetch_status_name_by_key(Va::TaskWfAutomationDefinition::TASK_PARENT[@parent_mod_id], field_value.to_i)
    when :application
      Software::ApplicationConstants.status_names_by_key[field_value.to_i]
    else
      Itil::Status.status_id_by_key(Account.current, type.to_s)[field_value.to_i]
    end
  end

  def get_type_for_module(field_value, type = nil)
    return if field_value.nil?
    return I18n.t('any_val.any_status') if field_value == '--'
    type = type || @module_type
    case type
    when :application
      Software::ApplicationConstants.type_names_by_key[field_value.to_i]
    end
  end

  def get_source_for_module(field_value, type = nil)
    return if field_value.nil?
    return I18n.t('any_val.any_status') if field_value == '--'
    type = type || @module_type
    case type
    when :application
      Software::ApplicationConstants.source_names_by_key[field_value.to_i]
    when :applicationuser
      Software::ApplicationUserConstants.source_names_by_key[field_value.to_i]
    end
  end

  def get_category_for_module(field_value, type = nil)
    return if field_value.nil?
    return I18n.t('any_val.any_status') if field_value == '--'
    type = type || @module_type
    case type
    when :application
      Software::ApplicationConstants.category_names_by_key[field_value.to_i]
    end
  end

  def get_state_for_module(field_value, type = nil)
    return if field_value.nil?
    return I18n.t('any_val.any_status') if field_value == '--'
    type = type || @module_type
    case type
    when :applicationuser
      Software::ApplicationUserConstants.state_names_by_key[field_value.to_i]
    end
  end

  def get_publisher_for_module(field_value, type = nil)
    return if field_value.nil?
    return I18n.t('any_val.any_status') if field_value == '--'
    type = type || @module_type
    case type
    when :application
      Software::ApplicationConstants.publisher_names_by_key[field_value.to_i]
    end
  end

  def fetch_field_name_for_ids(source_ids, target_ids, table_name, default_hash = {})
    columns_to_fetch = get_columns_to_fetch(table_name)
    ids = [source_ids, target_ids].flatten.compact - default_hash.keys
    key = table_name.eql?('workspaces') ? :display_id : :id
    names_hash = account.safe_send(table_name).where(key => ids.map(&:to_i)).select(columns_to_fetch).each_with_object({}) { |record, hsh| hsh[record.safe_send(key).to_s] = record.name } if ids.present?
    old_name = get_array_value(names_hash, source_ids, default_hash) if source_ids
    new_name = get_array_value(names_hash, target_ids, default_hash) if target_ids
    [old_name, new_name]
  end

  def get_array_value(names_hash, ids, default_hash)
    return ids if Account.current.er_subflow_list? && ids.is_a?(String) && (ids.include?(INPUT_DATA) || ids.match?(SUBFLOW_MULTILEVEL_LABEL_REGEX))
    return default_hash[ids] || names_hash[ids] unless ids.is_a?(Array)
    ids.map do |id|
      if default_hash[id].present?
        default_hash[id]
      elsif Account.current.er_subflow_list? && id.is_a?(String) && (id.include?(INPUT_DATA) || id.match?(SUBFLOW_MULTILEVEL_LABEL_REGEX))
        id
      else
        names_hash[id]
      end
    end
  end

  def get_field_changes(old_ids, new_ids, field_name)
    changes = {}
    return if old_ids == new_ids
    changes[:id] = [old_ids, new_ids]
    table_name = get_table_name_for_field(field_name)
    field_hash = get_hash_based_on_field(field_name)
    changes[:name] = fetch_field_name_for_ids(old_ids, new_ids, table_name, field_hash)
    changes
  end

  def get_field_changes_from_api(old_ids, new_ids, field_name)
    changes = {}
    return if old_ids == new_ids
    changes[:id] = [format_ids(old_ids), format_ids(new_ids)]
    field_hash = get_hash_based_on_field(field_name)
    changes[:name] = JourneyService::Utils.fetch_journey_field_name_for_ids(old_ids, new_ids, field_hash)
    changes
  end

  def get_field_changes_from_inventory(old_ids, new_ids, field_name)
    changes = {}
    return if old_ids == new_ids
    changes[:id] = [old_ids, new_ids]
    entity = Itam::WorkflowUtils::WF_CONDITION_ID_TO_ITAM_ENTITY.key?(field_name.to_sym) ? Itam::WorkflowUtils::WF_CONDITION_ID_TO_ITAM_ENTITY[field_name.to_sym] : field_name
    changes[:name] = Itam::WorkflowUtils.entity_names_for_central_changes(old_ids, new_ids, entity)
    changes
  end

  def format_ids(ids)
    if ids.is_a?(Array)
      ids.map(&:to_i)
    elsif ids.is_a?(String)
      ids.to_i
    else
      ids
    end
  end

  def build_dropdown_changes(old_field, new_field)
    return if old_field.dig(:value) == new_field.dig(:value)
    {id: [old_field.dig(:value), new_field.dig(:value)]}
  end

  def get_table_name_for_field(field_name)
    case field_name
    when :send_email_to_agent, :responder_id, :set_requester, :set_request_for, :user_id, :owner_id, :agent_id, :reporting_manager_id,
        :wf_department_head, :wf_reporting_manager, :requesters, :agents, :all_users, :share_ticket_with, :requester_id, :add_a_cc
      'users'
    when :send_email_to_group, :group_id, :group_ids, :group
      'groups'
    when :department_id, :departments, :department_id_value, :dept_ids, :department_ids, :department
      'departments'
    when :role_ids
      'roles'
    when :wf_requester_groups
      'requester_groups'
    when :location_id, :location, :locations
      'cmdb_locations'
    when :requested_item_added, :requested_catalog_items
      'catalog_items'
    when :requested_catalog_categories
      'catalog_categories'
    when :ci_type_id
      'ci_types'
    when :add_watcher, :performer, :add_itil_watcher
      'technicians'
    when :assets, :associated_asset_ids, :impacted_service_ids
      'config_items'
    when :workspace_id
      'workspaces'
    when :software_name
      'cmdb_applications'
    when :contract
      'cmdb_contracts'
    when :cabs
      'cabs'
    end
  end

  def get_hash_based_on_field(field_name)
    case field_name
    when :send_email_to_agent, :add_watcher, :add_itil_watcher
      (@module_type == :configitem) ? { '0' => I18n.t('cmdb.items.new.managed_by')} : {'-2' => I18n.t('admin.workflow.event_performer'), '0' => I18n.t('admin.observer_rules.assigned_agent'), '--' => I18n.t('any_val.any')}
    when :send_email_to_group
      (@module_type == :configitem) ? { '0' => I18n.t('cmdb.items.new.group')} : { '0' => I18n.t('admin.observer_rules.assigned_group') }
    when :responder_id, :user_id, :owner_id, :agent_id, :location_id, :location, :reporting_manager_id, :ci_type_id, :requesters,
        :wf_department_head, :wf_reporting_manager, :agents, :all_users, :locations, :wf_requester_groups
      {'' => I18n.t('none'), '-2' => I18n.t('admin.observer_rules.event_performer'), '--' => I18n.t('any_val.any')}
    when :group_id
      {'' => I18n.t('none'), '--' => I18n.t('any_val.any_group')}
    when :send_email_to, :send_approval_mail, :share_ticket_with, :set_requester, :set_request_for, :add_a_cc
      (@module_type == :configitem) ? {} : { '0' => I18n.t(msp_content_change('itil.departments.department_head')),  '-2' => I18n.t('admin.workflow.event_performer'), '-3' => I18n.t('user.reporting_manager'), '-4' => I18n.t('admin.workflow.cc_users'), '-5' => ((@module_type == :ticket) ? I18n.t('admin.workflow.dialog.requested_for') : I18n.t('admin.workflow.dialog.requester')), '-6' => I18n.t('sla_policy.assigned_agent'), '-12' => I18n.t('js_translations.workflows.approvers'), '-11' => I18n.t('js_translations.workflows.assignee_of_tasks'), '-10' => I18n.t('js_translations.workflows.owners_of_impacted_services'), '-9' => I18n.t('admin.workflow.all_cc_users'), '-8' => I18n.t('admin.workflow.reply_cc_users'), '-13' => I18n.t('admin.workflow.placeholders.requested_for'), '-14' => I18n.t('admin.workflow.application_user') }
    else
      {'' => I18n.t('none'), '--' => I18n.t('any_val.any')}
    end
  end

  def get_operation_type(old_field, new_field)
    # old_action present - deleted, new action present - created
    return if old_field[:name] == new_field[:name]
    operation_type = {}
    operation_type[:operation] = old_field[:name] ? 'deleted' : 'created'
    operation_type
  end

  def msp_content_change(key)
    account.msp_enabled? ? "#{key}_msp" : key
  end

  def get_conditional_status(old_value, new_value, field_type)
    return status_array_checker(new_value[:value], field_type) if old_value[:value] == new_value[:value]
    changes = {}
    changes[:id] = [old_value[:value], new_value[:value]]
    changes[:name] = [status_array_checker(old_value[:value], field_type), status_array_checker(new_value[:value], field_type)]
    changes
  end

  def status_array_checker(field_value, field_type)
    return if field_value.nil?
    field_value.is_a?(Array) ? field_value.map { |value| get_status_for_module(value, field_type) } : [get_status_for_module(field_value, field_type)]
  end

  def get_conditional_source(old_value, new_value, field_type)
    return source_array_checker(new_value[:value], field_type) if old_value[:value] == new_value[:value]
    changes = {}
    changes[:id] = [old_value[:value], new_value[:value]]
    changes[:name] = [source_array_checker(old_value[:value], field_type), source_array_checker(new_value[:value], field_type)]
    changes
  end

  def source_array_checker(field_value, field_type)
    return if field_value.nil?
    field_value.is_a?(Array) ? field_value.map { |value| get_source_for_module(value, field_type) } : [get_source_for_module(field_value, field_type)]
  end

  def get_conditional_type(old_value, new_value, field_type)
    return type_array_checker(new_value[:value], field_type) if old_value[:value] == new_value[:value]
    changes = {}
    changes[:id] = [old_value[:value], new_value[:value]]
    changes[:name] = [type_array_checker(old_value[:value], field_type), type_array_checker(new_value[:value], field_type)]
    changes
  end

  def type_array_checker(field_value, field_type)
    return if field_value.nil?
    field_value.is_a?(Array) ? field_value.map { |value| get_type_for_module(value, field_type) } : [get_type_for_module(field_value, field_type)]
  end

  def get_conditional_category(old_value, new_value, field_type)
    return category_array_checker(new_value[:value], field_type) if old_value[:value] == new_value[:value]
    changes = {}
    changes[:id] = [old_value[:value], new_value[:value]]
    changes[:name] = [category_array_checker(old_value[:value], field_type), category_array_checker(new_value[:value], field_type)]
    changes
  end

  def category_array_checker(field_value, field_type)
    return if field_value.nil?
    field_value.is_a?(Array) ? field_value.map { |value| get_category_for_module(value, field_type) } : [get_category_for_module(field_value, field_type)]
  end

  def get_conditional_state(old_value, new_value, field_type)
    return state_array_checker(new_value[:value], field_type) if old_value[:value] == new_value[:value]
    changes = {}
    changes[:id] = [old_value[:value], new_value[:value]]
    changes[:name] = [state_array_checker(old_value[:value], field_type), state_array_checker(new_value[:value], field_type)]
    changes
  end

  def state_array_checker(field_value, field_type)
    return if field_value.nil?
    field_value.is_a?(Array) ? field_value.map { |value| get_state_for_module(value, field_type) } : [get_state_for_module(field_value, field_type)]
  end

  def get_conditional_publisher(old_value, new_value, field_type)
    return publisher_array_checker(new_value[:value], field_type) if old_value[:value] == new_value[:value]
    changes = {}
    changes[:id] = [old_value[:value], new_value[:value]]
    changes[:name] = [publisher_array_checker(old_value[:value], field_type), publisher_array_checker(new_value[:value], field_type)]
    changes
  end

  def publisher_array_checker(field_value, field_type)
    return if field_value.nil?
    field_value.is_a?(Array) ? field_value.map { |value| get_publisher_for_module(value, field_type) } : [get_publisher_for_module(field_value, field_type)]
  end

  def ticket_source(field_value)
    return if field_value.nil?
    return field_value if Account.current.er_subflow_list? && field_value.is_a?(String) && (field_value.include?(INPUT_DATA) || field_value.include?('.'))
    return I18n.t('observer_events.any_source') if field_value == '--'
    Hash[Helpdesk::TicketSource.active_source_choices_by_id(account)][field_value.to_i]
  end

  def custom_field_type_and_label_for_module(field_name, key = :name)
    case @module_type
    when :ticket, :problem, :change, :release
      # {:name=>"custom_drop_down_1591866594", :value=>"Second Choice", :field_type=>"custom_dropdown"}
      flexi_field = {}
      key = Itil::MultiselectMethods::MS_MODULE_COL[@module_type.to_s] if all_lookup_fields?(field_name.to_s) || ticket_text_para_fields?(field_name.to_s) || ( field_name.to_s.starts_with?(Import::CustomField::GLOBAL_COMMON_PREFIX))
      flexi_field = workspace.safe_send("#{@module_type}_fields_from_cache").detect { |field| field.safe_send(key).eql?(field_name.to_s) } || {}
      return flexi_field[:field_type], flexi_field[:label]
    when :ittask
      # Task workflows (target: task) keep module_type :ittask; labels live on the parent ticket/problem/change/release task form.
      ittask_field_type_and_label(field_name, key)
    when :configitem
      account.ci_type_fields.where(name: field_name.to_s).pluck(:field_type, :label).first
    end
  end

  def task_parent_entity_for_ittask_workflow
    resolved_workflow = ittask_resolve_workflow_record
    cfg = resolved_workflow&.additional_config
    parent_id = cfg&.dig(:task_parent_id) || cfg&.dig('task_parent_id')
    Va::TaskWfAutomationDefinition::TASK_PARENT[parent_id] if parent_id
  end

  def deleted_field_label(field_name, field_type, changes)
    if field_name.blank? && [:ticket, :problem, :change, :release, :configitem, :ittask].include?(@module_type)
      changes[:field_deleted] = true
      I18n.t("admin.audit_log.fields.#{field_type}") || field_type.humanize
    else
      field_name
    end
  end

  def convert_ids_to_values(data, type = nil)
    return {} if data.blank?
    data = data.is_a?(Array) ? data : Array(data)
    module_name = type || @module_type
    if module_name.to_s.eql?('ticket') && !@picklist_choices.nil?
      return @picklist_choices.filter_map { |f| f.value if data.include?(f.id) }
    end
    picklist_model = module_name.to_s.eql?('ticket') ? 'Helpdesk::PicklistValue' : 'Itil::PicklistValue'
    choices = ActiveRecord::Base.const_get(picklist_model).values_by_display_ids(data).each_with_object({}) { |k, hash| hash[k.display_id] = k.value }
    choices_list = []
    data.map(&:to_i).each { |val| choices_list << (choices[val] || -1) }
    return choices_list
  end

  def preprocess_user_ids(old_action, new_action)
    old_user_ids = old_action[:value] || []
    new_user_ids = new_action[:value] || []
    old_user_ids, new_user_ids = sanitize_appr_user_ids(old_user_ids, new_user_ids, old_action, new_action) if old_action[:name].eql?('send_approval_mail') || new_action[:name].eql?('send_approval_mail')
    old_user_ids = Array(old_user_ids) if old_user_ids.is_a?(String)
    new_user_ids = Array(new_user_ids) if new_user_ids.is_a?(String)
    old_lookup_values = (old_action&.dig(:lookup_data).present? && old_action&.dig(:lookup_data).is_a?(String)) ? Array(old_action&.dig(:lookup_data)) : old_action&.dig(:lookup_data)
    new_lookup_values = (new_action&.dig(:lookup_data).present? && new_action&.dig(:lookup_data).is_a?(String)) ? Array(new_action&.dig(:lookup_data)) : new_action&.dig(:lookup_data)
    old_user_ids.concat(old_lookup_values) if old_lookup_values.present?
    new_user_ids.concat(new_lookup_values) if new_lookup_values.present?
    [old_user_ids, new_user_ids]
  end

  # Symbolized reader rows from the action (any shape); used only for matching, not mutating the source hashes.
  def reader_rows_for_placeholder_resolution(readers_raw)
    Array(readers_raw).filter_map do |rd|
      rd.is_a?(Hash) ? rd.symbolize_keys : nil
    end
  end

  # Reader-workflow rows only (R1… / parent: reader). Used when merging send_email_to buckets so we do not remap unrelated reader metadata.
  def reader_workflow_rows_for_send_email_merge(readers_raw)
    reader_rows_for_placeholder_resolution(readers_raw).select do |r|
      r[:parent].to_s == 'reader' || r[:id].to_s.match?(/\AR\d+/i)
    end
  end

  # Rows that participate in reader placeholder resolution (excludes bare numeric ids used as unrelated metadata).
  def reader_placeholder_row_eligible?(reader)
    return false if reader.blank?
    sym = reader.is_a?(Hash) ? reader.symbolize_keys : {}
    rid = sym[:id].to_s
    sym[:id].eql?(INPUT_DATA) || rid.match?(SUBFLOW_LABEL_REGEX) || sym[:parent].to_s == 'reader' || rid.match?(/\AR\d+/i)
  end

  # Replace a single placeholder using +entries+ when it matches a reader row; otherwise returns +value+ unchanged (same type / object when no match).
  def resolve_reader_placeholder_value(value, entries)
    return resolve_reader_placeholder_for_hash_value(value, entries) if value.is_a?(Hash)
    resolve_reader_placeholder_string_value(value, entries)
  end

  def resolve_reader_placeholder_string_value(value, entries)
    return value unless value.is_a?(String)

    stripped = value.strip
    # Audit / Hypertrail: keep liquid-style tokens exactly as configured (do not map to reader row labels).
    return value if stripped.match?(/\A\{\{.+\}\}\z/m)
    return value if entries.blank?

    eligible = Array(entries).select { |r| reader_placeholder_row_eligible?(r) }
    return value if eligible.blank?

    resolve_reader_name_from_string_or_self(value, eligible)
  end

  def resolve_reader_placeholder_for_hash_value(value, entries)
    return value if entries.blank?
    sym = value.symbolize_keys
    if sym[:type].to_s == 'readers' && sym[:value].present?
      inner = resolve_reader_placeholder_value(sym[:value], entries)
      unless inner.eql?(sym[:value])
        out = value.dup
        if out.key?('value')
          out['value'] = inner
        else
          out[:value] = inner
        end
        return out
      end
    end
    value
  end

  def resolve_reader_name_from_string_or_self(value, eligible)
    find_reader_name_for_string_placeholder_value(value, eligible) || value
  end

  def find_reader_name_for_string_placeholder_value(value, eligible)
    eligible.filter_map do |r|
      next unless reader_row_matches_string_placeholder?(r, value)

      r[:name].presence
    end.first
  end

  def reader_row_matches_string_placeholder?(row, value)
    rid = row[:id].to_s
    rval = row[:value].to_s
    rname = row[:name].to_s
    value == rval || value == rid ||
      (rval.present? && value == "#{rid}.#{rval}") ||
      (rname.present? && value == rname)
  end

  # Recursively resolve reader placeholders in action :value (arrays, hashes, strings) for audit diffs.
  def deep_resolve_reader_placeholder(value, entries)
    return value if entries.blank?
    return value if value.nil?
    case value
    when String, Hash
      resolve_reader_placeholder_value(value, entries)
    when Array
      value.map { |v| deep_resolve_reader_placeholder(v, entries) }
    else
      value
    end
  end

  # rubocop:disable all
  def preprocess_subflow_based_user_ids(user_ids, action)
    return user_ids if user_ids.blank?
    readers_raw = action.is_a?(Hash) ? (action[:readers] || action['readers']) : nil
    entries = reader_rows_for_placeholder_resolution(readers_raw)
    user_ids.map do |user_id|
      if Account.current.er_wf_approval_group_ui_migration? && user_id.is_a?(Hash) && user_id[:type] == 'readers' && user_id[:value].is_a?(String) && (user_id[:value].start_with?("#{INPUT_DATA}.") || user_id[:value].match?(SUBFLOW_MULTILEVEL_LABEL_REGEX))
        input_key = user_id[:value].split('.', 2)[1]
        reader_key = user_id[:value].start_with?("#{INPUT_DATA}.") ? INPUT_DATA.to_sym : user_id[:value].split('.')[0].to_sym
        user_id[:value] = action.dig(:meta, :readers, reader_key, input_key.to_sym, :name) || user_id
        user_id
      else
        # String tokens (e.g. const user ids like user_123) must match all reader rows with value/name, not
        # only rows allowed by reader_placeholder_row_eligible? (R*/Input Data / parent reader).
        if user_id.is_a?(String)
          find_reader_name_for_string_placeholder_value(user_id, entries) || user_id
        else
          resolve_reader_placeholder_value(user_id, entries)
        end
      end
    end
  end
  # rubocop:enable all

  def sanitize_appr_user_ids(old_user_ids, new_user_ids, old_action, new_action)
    old_user_ids = preprocess_subflow_based_user_ids(old_user_ids, old_action) if Account.current.er_subflow_list?
    new_user_ids = preprocess_subflow_based_user_ids(new_user_ids, new_action) if Account.current.er_subflow_list?
    return [old_user_ids, new_user_ids] unless Account.current.parallel_approvals? || Account.current.er_wf_approval_group_ui_migration?

    old_user_ids = old_action[:meta].nil? ? old_user_ids : collect_approval_v2(old_action)
    new_user_ids = new_action[:meta].nil? ? new_user_ids : collect_approval_v2(new_action)
    [old_user_ids, new_user_ids]
  end

  def collect_approval_v2(action)
    result_values = []
    action[:value].each do |item|
      case item[:type]
      when 'readers'
        result_values << item[:value] if Account.current.er_subflow_list? && item[:value].is_a?(String) && (item[:value].start_with?(INPUT_DATA) || item[:value].match?(SUBFLOW_MULTILEVEL_LABEL_REGEX))
      when 'sr_lookup_fields'
        result_values << item[:value].split('.', 2)[1]
      when 'const_users', 'user_data', 'cab_agents'
        result_values << item[:value].to_s
      else
        result_values << item[:value]
      end
    end
    result_values
  end

  def get_user_list_changes(old_user_ids, new_user_ids)
    user_ids = [old_user_ids, new_user_ids].flatten.compact
    users_hash = account.technicians.where(id: user_ids).select('id, name, string_uc02').each_with_object({}) { |user, hsh| hsh[user.id.to_s] = user.name }
    old_action_name = users_hash.values_at(*old_user_ids) if old_user_ids.present?
    new_action_name = users_hash.values_at(*new_user_ids) if new_user_ids.present?
    [old_action_name, new_action_name]
  end

  def get_nested_category_values(category, key, nested_field)
    return unless category.present?
    category_hash = {'--' => I18n.t('any_val.any_value'), '' => I18n.t('none')}
    category_list = []
    category_list << category[key]
    category[nested_field].each { |nested_field| category_list << nested_field.dig(:value) } if category[nested_field].present?
    category_list.collect! { |nested_category| category_hash.key?(nested_category) ? category_hash[nested_category] : nested_category }
    category_list
  end

  def get_custom_field_type_for_module(old_field, new_field, field_type_from_db)
    if @module_type == :configitem
      asset_dom_type = Cmdb::CiTypeField::FIELD_CLASS[field_type_from_db.to_sym][:dom_type]
      AssetWorkflowUtil::DOM_TYPE_VS_CF_WF_FIELD_TYPE[asset_dom_type]
    else
      old_field[:field_type] || new_field[:field_type] || field_type_from_db
    end
  end

  def get_asset_table_names(action_name)
    case action_name
    when 'default_vendor'
      'itil_vendors'
    when 'default_aws_account'
      'aws_accounts'
    when 'default_domain'
      'domains'
    when 'default_product'
      'itil_products'
    end
  end

  # rubocop:disable Metrics/AbcSize
  def get_asset_field_changes(old_val, new_val, field_name)
    default_hash = {'' => I18n.t('none'), '--' => I18n.t('any_val.any')}
    case field_name
    when 'default_vendor', 'default_aws_account', 'default_domain', 'default_product'
      table_name = get_asset_table_names(field_name)
      fetch_field_name_for_ids(old_val, new_val, table_name, default_hash)
    when 'default_aws_region'
      old_value = default_hash[old_val] || Itil::AwsConstants::REGION_NAMES_BY_ID[old_val.to_i]
      new_value = default_hash[new_val] || Itil::AwsConstants::REGION_NAMES_BY_ID[new_val.to_i]
      [old_value, new_value]
    when 'default_asset_state'
      ids = [old_val, new_val].flatten.compact - default_hash.keys
      asset_states = Hash[account.ci_asset_states.where(state_id: ids.map(&:to_i)).pluck(:state_id, :name)]
      [default_hash[old_val] || get_asset_state_trans(asset_states, old_val), default_hash[new_val] || get_asset_state_trans(asset_states, new_val)]
    end
  end
  # rubocop:enable Metrics/AbcSize

  def get_asset_state_trans(asset_states, asset_state_value)
    return if asset_state_value.nil?
    I18n.t("ci_type_fields.asset_state.#{Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES[asset_states[asset_state_value.to_i]]}")
  end

  def all_lookup_fields?(field_name)
    field_name.to_s.starts_with?(Itil::ChangeField::MSCF_COL_PREFIX) || field_name.to_s.starts_with?(Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]) || field_name.to_s.starts_with?(Import::CustomField::LF_VIR_COL_PREFIX)
  end

  def ticket_text_para_fields?(field_name)
    (field_name.starts_with?(Import::CustomField::NON_FF_VIR_COL_PREFIX[:text]) || field_name.starts_with?(Import::CustomField::NON_FF_VIR_COL_PREFIX[:paragraph]))
  end

  def lookup_field_values(args)
    module_type = Itil::WorkflowConditionCentralMethods::MODULE_MAPPING.key(args[:multilevel_key]) || @module_type
    field_name = (module_type == :configitem) ? 'ci_type' : module_type
    lf = Account.current.safe_send("#{field_name}_fields_from_cache").detect { |f| [f.safe_send(MS_MODULE_COL[module_type]), f.safe_send(:name)].include?(args[:name]) }
    return unless lf.present? && lf&.data_source.present?
    %I(from to value).each do |type|
      args[type] = lookup_values(lf.data_source, args[type], lf) if args[type].present?
    end
  end

  def lookup_values(datasource, value, field)
    if value == Va::WfAutomationDefinition::BLANK_VALUE
      lookup_value = I18n.t('any_val.any')
    elsif field.bo_lookup?
      lookup_value = LookupFields::ViewHandler.bo_source_values(field.bo_id, value)
    else
      lookup_value = LookupFields::ViewHandler.get_datasource_value(datasource, value)
    end
    return value.is_a?(Array) ? (lookup_value&.collect { |val| val[1] } || []) : lookup_value
  end

  private

  # Chained resolution: @workflow, then load_workflow(id), then workflow reader (same as ||= with modifier-if).
  def ittask_resolve_workflow_record
    resolved = @workflow
    resolved ||= load_workflow(workflow_id) if respond_to?(:workflow_id) && workflow_id.present?
    resolved ||= workflow if respond_to?(:workflow) && workflow.present?
    resolved
  end

  # Resolves task-form custom field metadata for ittask workflows (audit / central payload).
  def ittask_field_type_and_label(field_name, key)
    return [nil, nil] if field_name.blank?
    parent_mod = task_parent_entity_for_ittask_workflow
    return [nil, nil] unless parent_mod
    fields = account.task_fields_from_cache(parent_mod)
    return [nil, nil] if fields.blank?
    lookup_key = ittask_task_form_lookup_key(parent_mod, field_name, key)
    flexi_field = ittask_detect_task_form_field(fields, field_name, lookup_key)
    return [nil, nil] unless flexi_field
    [flexi_field.field_type, flexi_field.label]
  end

  def ittask_task_form_lookup_key(parent_mod, field_name, key)
    return key unless key == :name

    fn = field_name.to_s
    needs_ms_col = all_lookup_fields?(fn) || ticket_text_para_fields?(fn) || fn.starts_with?(Import::CustomField::GLOBAL_COMMON_PREFIX)
    return key unless needs_ms_col

    ms_col = Itil::MultiselectMethods::MS_MODULE_COL[parent_mod.to_s]
    ms_col.presence || key
  end

  # rubocop:disable all
  # Three full-list scans in priority order (lookup column, then name, then column_name).
  # Cannot use one detect { a || b || c }: a later field’s name must not beat an earlier field’s lookup match.
  def ittask_detect_task_form_field(fields, field_name, lookup_key)
    name_str = field_name.to_s
    fields.detect do |form_field|
      form_field.respond_to?(lookup_key) && form_field.safe_send(lookup_key).to_s.eql?(name_str)
    end ||
      fields.detect { |form_field| form_field.safe_send(:name).to_s.eql?(name_str) } ||
      fields.detect do |form_field|
        form_field.respond_to?(:column_name) && form_field.column_name.to_s.eql?(name_str)
      end
  end
  # rubocop:enable all
end
