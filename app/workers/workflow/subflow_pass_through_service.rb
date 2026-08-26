# frozen_string_literal: true
module Workflow
  class SubflowPassThroughService < PassThroughService
    attr_reader :execution_job_id, :context_manager
    def initialize(flow_root:, workflow:, evaluate_on:, doer: nil, execution_job_id:)
      super(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on, doer: doer)
      raise_exe_jid_required if execution_job_id.nil?
      @context_manager = Workflow::Factories::ContextManagerFactory.create(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on, execution_job_id: execution_job_id)
    end

    def execute
      log_infos('starting')

      @current_node = get_current_node
      curr_node_type = node_type(@current_node)
      log_infos('Triggering before call')
      context_manager.before_call
      special_node_encountered = false

      log_infos('Triggering Node Execution')
      special_node_encountered = execute_workflow_nodes(curr_node_type, special_node_encountered)

      log_infos('Triggering After call')
      context_manager.after_call
      set_action_executed_flag
      [special_node_encountered, evaluate_on]
    end

    private

    def execute_workflow_nodes(curr_node_type, special_node_encountered)
      until @current_node.nil?
        if curr_node_type.eql?(:event)
          log_infos('Hidden node encounter')
          handle_event_node
          special_node_encountered = true
          break
        else
          execute_other_node(curr_node_type)
          curr_node_type = node_type(@current_node)
        end
      end
      special_node_encountered
    end

    def raise_exe_jid_required
      log_infos('Execution JobID not present')
      raise Workflow::Exceptions::Subflow::ExecutionJobIdRequired.new("workflow: #{workflow.id}, evaluate_on: #{evaluate_on.id}, jid: #{Current.wf_jid}")
    end
  end
end
