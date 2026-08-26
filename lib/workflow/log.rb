# frozen_string_literal: true
class Workflow::Log
  include Va::OrchestrationNode
  include Va::WebrequestNode
  include Va::ExpressionNode
  attr_accessor :event_uuid, :id, :workflow_id, :workflow_title, :workflow_type, :node_id, :node_details, :node_label,
    :node_context_data, :timestamp, :source, :source_type, :seq, :message, :status, :node_type, :workspace_id, :subflow,
    :subflow_id, :subflow_title, :loop_block, :loop_block_id, :loop_block_title

  include ::UtilityConcerns::CentralService
  include Va::TimerNode

  # using formserv param here so that it can be bypass the AR callbacks
  central_publishable central_target: :workflow_execution, blueprint: Workflow::LogBlueprint, formserv: true

  def central_v2_operation
    :create
  end

  def payload_type(operation)
    :workflow_execution
  end

  def generate_event_id
    self.event_uuid = UUIDTools::UUID.timestamp_create.hexdigest
  end

  def status_message(status_code)
    case status_code
    when 200..299
      'success'
    when 300..499
      'completed_with_errors'
    else
      'failure'
    end
  end

  # rubocop:disable Metrics/AbcSize
  def set_central_properties(meta_data, mod, workflow_name, node_label, node_id, output_meta, job_id, source, node_type, workspace_id = nil)
    self.id = job_id
    self.workflow_id = meta_data['workflow_id']
    self.workflow_title = workflow_name
    self.node_id = node_id
    self.workflow_type = 'event_workflow'
    self.node_type = node_type
    self.node_label = node_label
    self.timestamp = meta_data['timestamp']
    self.source = source
    self.source_type = mod
    self.seq = DateTime.now().strftime('%s%6N')
    self.workspace_id = workspace_id || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    update_subflow_details(meta_data) if Account.current.er_subflows?
    update_loop_block_details(meta_data) if Account.current.er_wf_loop_node?
    respond_to?("generate_#{node_type}_logs".to_sym) ? safe_send("generate_#{node_type}_logs", output_meta, meta_data) : generate_default_logs(output_meta, meta_data)
  end

  def update_subflow_details(meta_data)
    workflow = Account.current.workflows.find(meta_data['workflow_id'])
    return unless workflow&.subflow?

    subflow_node_id = meta_data['subflow_node_id']
    subflow_node = Workflow::WorkflowNode.find_by(account_id: Account.current.id, id: subflow_node_id)
    if subflow_node.nil? || subflow_node.workflow.nil?
      Rails.logger.info('[EXECUTION_LOGS] insufficient or invalid subflow node details, skipping execution logs')
      return
    end

    parent_workflow = subflow_node.workflow
    parent_workflow = Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, subflow_id: parent_workflow.id)&.node&.workflow || parent_workflow if Account.current.er_wf_loop_node? && parent_workflow.loop_block?
    self.subflow_id = workflow_id
    self.subflow_title = workflow_title
    self.workflow_id = parent_workflow.id
    self.workflow_title = parent_workflow.name
    self.subflow = true
  end

  def update_loop_block_details(meta_data)
    workflow = Account.current.workflows.find_by(id: meta_data['workflow_id'])
    return unless workflow&.loop_block?

    node_id = meta_data['loop_node_id']
    loop_block_node = Workflow::WorkflowNode.find_by(account_id: Account.current.id, id: node_id)
    if loop_block_node.nil? || loop_block_node.workflow.nil?
      Rails.logger.info('[EXECUTION_LOGS] insufficient or invalid loop_block details, skipping execution logs')
      return
    end

    self.loop_block_id = workflow_id
    self.loop_block_title = loop_block_node.label
    self.workflow_id = loop_block_node.workflow_id
    # Use parent workflow name for filtering; loop_block_title holds the loop block label for display
    self.workflow_title = loop_block_node.workflow.name
    self.loop_block = true
  end

  def generate_default_logs(output_meta, meta_data)
    self.node_context_data = JSON.parse(meta_data['node_data'])
    self.status = output_meta['status']
    self.node_details = node_label
    self.message = "#{output_meta['system_message']}"
  end
  # rubocop:enable Metrics/AbcSize
end
