# frozen_string_literal: true

module Workflow
  module Callback
    module Executor
      class Approval < Workflow::Callback::Executor::Base
        include Workflow::ApprovalSetsHelper

        attr_reader :args, :event, :evaluate_on, :doer, :user, :is_global_workflow

        def initialize(args)
          @args = args
          # Fetch records at initialization (raises exception if not found)
          @event = find_record(Workflow::WorkflowEvent, args[:wf_event_id], 'Workflow::WorkflowEvent')
          @event.approval_sets_resumption_status = args[:approval_sets_resumption_status]
          @evaluate_on = find_record(args[:mod_type].constantize, args[:entity_id], 'EvaluateOn', account_id: Account.current.id)
          @evaluate_on.instance_variable_set(:@subflow_node_id, args[:subflow_node_id])
          @evaluate_on.instance_variable_set(:@loop_node_id, args[:loop_node_id])
          @evaluate_on.instance_variable_set(:@current_iteration, args[:current_iteration])
          @evaluate_on.instance_variable_set(:@next_iteration, args[:next_iteration])
          @evaluate_on.instance_variable_set(:@total_iteration, args[:total_iteration])
          @doer = find_user(args[:user_id])
          @is_global_workflow = @event.workflow.workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        rescue => e
          handle_exception(e)
          raise e
        end

        private

        ## OVERRIDDEN METHODS START HERE ##

        # todo: Bulk API calls to clear the data.
        def nullify_waiting_event_id
          params = { filter_attributes: { id: args[:hidden_event_approval_set_ids] }, values_to_update: { wf_event_id: nil, wf_jid: nil, additional_data: nil } }
          clear_wf_event_from_approval_sets(params)
        end

        def set_thread_context
          super
          Thread.current[:approval_node_resumption] = true
          Thread.current[:skip_next_iteration] = args[:next_iteration]
          evaluate_on.instance_variable_set(:@approval_node_resumption, true)
        end

        def clear_thread_context
          super
          Thread.current[:approval_node_resumption] = nil
          Thread.current[:skip_next_iteration] = nil
          evaluate_on.instance_variable_set(:@approval_node_resumption, nil)
        end

        def node_type
          :approval
        end

        def can_log_workflow_execution?
          false
        end

        def cascade_enabled?
          false
        end

        def persist_context_on_resume?
          false
        end
      end
    end
  end
end
