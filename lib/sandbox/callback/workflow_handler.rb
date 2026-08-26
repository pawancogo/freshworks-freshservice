class Sandbox::Callback::WorkflowHandler

  include Sandbox::Utils
  include Sandbox::Constants

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    removed_event_ids = []
    updated_event_ids = []
    @audit_removed_event_node_ids = []
    @id, @operation, @wf_data = get_callback_hash(data, WORKFLOW_MODEL)
    data[WORKFLOW_EVENT_MODEL].each do |id, data_list|
      data_list.each do |operation, item|
        if operation.eql?(OPERATION_DELETED)
          removed_event_ids << id.to_i
          @audit_removed_event_node_ids << item[:wf_node]
        end
        updated_event_ids << id.to_i if operation.eql?(OPERATION_MODIFIED)
      end
    end
    data[WORKFLOW_NODE_MODEL].each do |_id, data_list|
      data_list.each do |operation, item|
        @audit_removed_event_node_ids << item[:wf_node] if operation.eql?(OPERATION_DELETED)
      end
    end
    @workflow = get_workflow
    @all_event_list = Workflow::WorkflowEvent.joins(:workflow).where(id: removed_event_ids).pluck("workflows.module_id, workflow_events.id")
    @modified_event_list = Workflow::WorkflowEvent.where(id: updated_event_ids)
    @workflow_events_data = data[WORKFLOW_EVENT_MODEL]
    load_workflow_events if @workflow.present? && @workflow_events_data.present?
    @workflow_nodes_data = data[WORKFLOW_NODE_MODEL]
    remove_workflow_index(removed_event_ids) if removed_event_ids.present?
  end

  def perform_post_sync_callbacks
    sync_schedule_workflow
    sync_schedule_workflow_event
    unbind_event_form_module_data
    reindex_main_event
    update_workflow_index if @operation.eql?(OPERATION_MODIFIED) || @operation.eql?(OPERATION_ADDED)
    @workflow.trigger_sb_central_changes(@operation) if @operation
  end

  def perform_workflow_audit_log
    # For workflow create, there is a lag in DB updation of events, So handled audit after post_sync
    begin
      return if @operation.eql?(OPERATION_DELETED)
      handle_workflow_event_changes if @workflow_events_data.present?
      handle_workflow_node_changes if @workflow_nodes_data.present?
      handle_deleted_nodes_in_draft_created if @operation.eql?(OPERATION_ADDED)
    rescue => e
      NewRelic::Agent.notice_error(e, {account_id: Account.current&.id, message: "error in sandbox audit log - #{e.message}"})
    end
  end

  private

  def update_workflow_index
    @workflow.send(:write_attribute, :id, @import_mapper_info[WORKFLOW_MODEL.to_sym][@id]) if @operation.eql?(OPERATION_ADDED)
    @workflow.main_event.workflow_activate_dependencies if @workflow.present? && @workflow.main_event.present?
  end

  def remove_workflow_index(removed_event_ids)
    events = Workflow::WorkflowEvent.where(id: removed_event_ids, account_id: Account.current.id)
    events.each do |event|
      next unless event.main_event?
      event.workflow_deactivate_dependencies
    end
  end

  def get_workflow
    if @operation.eql?(OPERATION_MODIFIED)
      workflow = Account.current.workflows.where(id: @id).first
      @wf_data.each { |column, value| workflow.send(:write_attribute, column, value[1]) }
    else
      workflow = Account.current.all_workflows.new
      @wf_data.each { |column, value| workflow.send(:write_attribute, column, value) }
    end
    workflow.instance_variable_set(:@model_changes, workflow.changes)
    workflow
  end

  # Audit log changes for workflow starts here

  def load_workflow_events
    wf_events_list = @workflow.events
    @old_event_flows = {}
    @hidden_events = []
    wf_events_list.each do |event|
      @old_event_flows[event.id] = event.flow
      @hidden_events << event.wf_node if event.invisible?
    end
  end

  def handle_workflow_event_changes
    @workflow_events_data.each do |id, data_list|
      data_list.each do |operation, data|
        workflow_event = get_wf_event_or_node_changes(:event, operation, id.to_i, data)
        workflow_event.trigger_sb_central_changes(@audit_removed_event_node_ids, @old_event_flows, @hidden_events, @workflow, @operation)
      end
    end
  end

  def handle_workflow_node_changes
    @workflow_nodes_data.each do |id, data_list|
      data_list.each do |operation, data|
        workflow_node = get_wf_event_or_node_changes(:node, operation, id.to_i, data)
        workflow_node.trigger_sb_central_changes(@audit_removed_event_node_ids, @old_event_flows, @hidden_events, @workflow, @operation)
      end
    end
  end

  def get_wf_event_or_node_changes(type, operation, id, data)
    wf_class_name = (type == :node) ? Workflow::WorkflowNode : Workflow::WorkflowEvent
    if operation.eql?(OPERATION_ADDED)
      workflow_class = wf_class_name.new
      data.each { |column, value| workflow_class.send(:write_attribute, column, value) }
      workflow_class[:id] = @import_mapper_info[wf_class_name.to_s.to_sym][id]
      workflow_class&.instance_variable_set(:@model_changes, workflow_class.changes)
      workflow_class&.instance_variable_set(:@operation, :create)
    elsif operation.eql?(OPERATION_MODIFIED)
      workflow_class = wf_class_name.find_by(id: id)
      workflow_class&.instance_variable_set(:@model_changes, data)
      workflow_class&.instance_variable_set(:@operation, :update)
    else
      workflow_class = wf_class_name.new
      data.each { |column, value| workflow_class.send(:write_attribute, column, value) }
      workflow_class&.instance_variable_set(:@destroyed, true)
      workflow_class&.instance_variable_set(:@operation, :destroy)
    end
    workflow_class
  end

  def handle_deleted_nodes_in_draft_created
    workflow_id = @workflow.id
    parent_id = @workflow.parent_id
    return if parent_id.nil?
    parent_workflow = Account.current.workflows.find_by(id: parent_id)
    current_workflow = Account.current.workflows.find_by(id: workflow_id)
    return if parent_workflow.blank? || current_workflow.blank?
    deleted_nodes = parent_workflow.nodes.pluck(:wf_node) - current_workflow.nodes.pluck(:wf_node)
    deleted_events = parent_workflow.events.pluck(:wf_node) - current_workflow.events.pluck(:wf_node)
    audit_log_nodes_deleted_in_draft(parent_workflow, deleted_events, :events, workflow_id) if deleted_events.present?
    audit_log_nodes_deleted_in_draft(parent_workflow, deleted_nodes, :nodes, workflow_id) if deleted_nodes.present?
  end

  def audit_log_nodes_deleted_in_draft(parent_workflow, deleted_nodes_or_events, node_type, workflow_id)
    deleted_nodes_or_events.each do |wf_node|
      node = parent_workflow.send(node_type).find_by(wf_node: wf_node)
      node.instance_variable_set(:@destroyed, true)
      node.instance_variable_set(:@operation, :destroy)
      node.trigger_sb_central_changes_on_destroy(parent_workflow, workflow_id)
    end
  end

  # Audit log changes for workflow ends here

  def reindex_main_event
    @modified_event_list.each do |event|
      event.workflow_activate_dependencies if event.main_event?
    end
  end

  def unbind_event_form_module_data
    event_hash = {}
    @all_event_list.each do |event_info|
      module_name = Workflow::WF_MODULES_LIST_INVERTED[event_info.first].to_sym
      event_hash[module_name] ||= []
      event_hash[module_name] << event_info.last
    end

    event_hash.each do |module_name, event_list|
      SidekiqWorker.enqueue(DetachWorkflow, { event_ids: event_list, account_id: Account.current.id, module_type: module_name })
    end
  end

  def sync_schedule_workflow
    only_wf_status_changed =
      @operation == OPERATION_MODIFIED &&
      @workflow.scheduled? &&
      @workflow.model_changes.key?('status') &&
      @workflow_events_data.blank?

    return unless only_wf_status_changed

    result = @workflow.active? ? @workflow.main_event.add_kairos_schedule : @workflow.main_event.remove_kairos_schedule
    raise StandardError, 'workflow_schedule_sync_failed' unless result
  end

  def sync_schedule_workflow_event
    @workflow_events_data.each do |id, data_list|
      data_list.each do |event_operation, data|
        wfe = get_wf_event_or_node_changes(:event, event_operation, id.to_i, data)
        wf = (@operation == OPERATION_DELETED) ? @workflow : Account.current.workflows.find(wfe.workflow_id)

        next unless wf.scheduled? && wfe.main_event?

        wfe.workflow = wf
        raise StandardError, 'workflow_schedule_sync_failed' unless sync_schedule_by_event_operation(wfe, wf, event_operation, @workflow)
      end
    end
  end

  def sync_schedule_by_event_operation(event, workflow, event_operation, sb_workflow)
    case event_operation
    when OPERATION_ADDED
      workflow.active? ? event.add_kairos_schedule : true
    when OPERATION_MODIFIED
      workflow.active? ? event.add_kairos_schedule : (sb_workflow.model_changes.key?('status') ? event.remove_kairos_schedule : true)
    when OPERATION_DELETED
      event.remove_kairos_schedule
    end
  end
end
