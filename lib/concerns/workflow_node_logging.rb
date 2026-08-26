# frozen_string_literal: true
module Concerns
  module WorkflowNodeLogging
    extend ActiveSupport::Concern

    # Common action constants
    ACTIONS = {
      EVENT_BEGINS: 'EVENT_BEGINS',
      EVENT_ENDS: 'EVENT_ENDS',
      SCHEDULED_WORKFLOW_BEGINS: 'SCHEDULED_WORKFLOW_BEGINS',
      SCHEDULED_WORKFLOW_ENDS: 'SCHEDULED_WORKFLOW_ENDS',
      SCHEDULED_WORKFLOW_ERROR: 'SCHEDULED_WORKFLOW_ERROR'
    }.freeze

    private

    # Logs node execution with standard format
    # @param node_type [Symbol] type of the node
    # @param evaluate_on [Object] the object being evaluated
    # @param workflow [Object] the workflow object
    # @param wf_node [Object] the current node unique identifier
    # @param status [Integer] HTTP status code
    # @param action [String] action being performed
    # @param data [Hash] additional data to log
    # @param event_id [Integer] the event ID
    def log_node_execution(node_type:, evaluate_on: nil, workflow: nil, wf_node: nil, status: HTTP::Status::OK, action: nil, data: nil, event_id: nil, print_path: false)
      WorkflowExecutionLogsBuilder.log_node(node_type, evaluate_on, workflow, wf_node, event_id, print_path) do |builder|
        builder.status(status)
               .action(action)
               .node_data(data)
      end
    end

    # Logs node errors with detailed information
    # @param node_type [Symbol] type of the node
    # @param evaluate_on [Object] the object being evaluated
    # @param workflow [Object] the workflow object
    # @param wf_node [Object] the current node unique identifier
    # @param event_id [Integer] the event ID
    def log_node_error(node_type, evaluate_on, workflow, wf_node, event_id: nil)
      WorkflowExecutionLogsBuilder.log_node_error(node_type, evaluate_on, workflow, wf_node, event_id)
    end

    # Logs event beginning
    def log_event_begins(evaluate_on, workflow, wf_node, data, event_id: nil)
      if Account.current.er_wf_execution_job_id?
        execution_job_id = Workflow::ExecutionJobTracker.new(evaluate_on, workflow.id, { tracker_method: :log_event_begins }).load_job_id
        Thread.current[:ev_jid] = execution_job_id# Unique job id for event execution, use existing if already available.
      else
        Thread.current[:ev_jid] = @execution_job_id || SecureRandom.uuid
      end
      Thread.current[:wf_path] = ''
      log_node_execution(node_type: :event, evaluate_on: evaluate_on, workflow: workflow, wf_node: wf_node, action: ACTIONS[:EVENT_BEGINS], data: data, event_id: event_id)
    end

    # Logs event completion
    def log_event_ends(evaluate_on, workflow, wf_node, event_id: nil)
      return if Current.wf_locked.present?
      log_node_execution(
        node_type: :event_ends,
        evaluate_on: evaluate_on,
        workflow: workflow,
        wf_node: wf_node,
        action: ACTIONS[:EVENT_ENDS],
        data: nil,
        event_id: event_id,
        print_path: true
      )
    end
  end
end
