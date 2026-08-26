# frozen_string_literal: true
module Workflow
  module ContextManagers
    class WorkflowContextManager < Base
      def initialize(flow_root:, workflow:, evaluate_on:)
        super(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on)
      end

      def load_execution_context
        if invisible? || evaluate_on.instance_variable_get(:@parent_trigger_event_context)
          load_context_data(evaluate_on, workflow.id)
        else
          tracker = execution_job_tracker(evaluate_on, workflow.id)
          tracker.store_job_id
        end
      end

      def load_context(evaluate_on, workflow_id)
        load_context_data(evaluate_on, workflow_id)
      end

      def before_call
        log_event_begins(evaluate_on, workflow, flow_root.wf_node, { te: flow_root.instance_variable_get(:@triggered_event), fl: flow_root.flow }, event_id: flow_root.id)
        super
      end

      def after_call
        log_event_ends(evaluate_on, workflow, flow_root.wf_node, event_id: flow_root.id)
        super
      end
    end
  end
end
