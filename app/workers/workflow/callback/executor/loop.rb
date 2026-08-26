# frozen_string_literal: true

module Workflow
  module Callback
    module Executor
      class Loop < Workflow::Callback::Executor::Base
        attr_reader :args, :evaluate_on, :doer, :user, :workflow, :is_global_workflow

        def initialize(args)
          @args = args
          @evaluate_on = find_record(args[:mod_class].constantize, args[:mod_id], 'EvaluateOn', account_id: Account.current.id)
          @doer = find_user(args[:observer_doer_id])
          @workflow = find_record(Workflow::WfBase, args[:workflow_id], 'Workflow')
          @is_global_workflow = @workflow.workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          @evaluate_on.instance_variable_set(:@subflow_node_id, args[:subflow_node_id])
          @evaluate_on.instance_variable_set(:@loop_node_id, args[:loop_node_id])
          @evaluate_on.instance_variable_set(:@current_iteration, args[:current_iteration])
          @evaluate_on.instance_variable_set(:@total_iteration, args[:total_iteration])
        rescue => e
          handle_exception(e)
          raise e
        end

        private

        def execute_cascade_workflows
          return if @evaluate_on.nil?
          resume_next_iteration if args[:next_iteration] && evaluate_on.instance_variable_get(:@loop_node_id).present? && evaluate_on.instance_variable_get(:@current_iteration).present?
          construct_approval_meta(@evaluate_on, true, 'LOOP_CALLBACK_EXECUTOR')
          save_evaluate_on(@evaluate_on)
        rescue Workflow::Exceptions::Subflow::SubflowDataMismatch => e
          @evaluate_on = e.message[:evaluate_on]
          construct_approval_meta(@evaluate_on, false, 'LOOP_CALLBACK_EXECUTOR')
          save_evaluate_on(@evaluate_on)
        rescue => e
          NewRelic::Agent.notice_error(e)
          raise e
        end

        def resume_next_iteration
          return unless (Account.current.er_subflows? && workflow.subflow?) || (Account.current.er_wf_loop_node? && workflow.loop_block?)
          Rails.logger.info('[LoopCallbackExecutor] Next iteration required')
          current_iteration = evaluate_on.instance_variable_get(:@current_iteration).to_i
          loop_node_id = evaluate_on.instance_variable_get(:@loop_node_id)
          node_mapping = Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, wf_node_id: loop_node_id)
          workflow_node = node_mapping.node
          loop_workflow = node_mapping.workflow
          evaluate_on.instance_variable_set(:@current_iteration, current_iteration)
          flow_root = workflow_node.event

          execution_job_id = get_execution_job_id(@evaluate_on, loop_workflow.id, { tracker_method: :post_callback_trigger })

          klass = Workflow::Factories::ContextManagerFactory.get_manager(flow_root.workflow.workflow_type)
          context_manager = klass.new(flow_root: flow_root, workflow: flow_root.workflow, evaluate_on: @evaluate_on)
          context_manager.load_context(@evaluate_on, flow_root.workflow.id)

          evaluate_on.instance_variable_set(:@current_iteration, current_iteration + 1)

          manager = Workflow::LoopOrchestrator.new(
            flow_root: flow_root,
            workflow: flow_root.workflow,
            evaluate_on: @evaluate_on,
            doer: doer,
            execution_job_id: execution_job_id,
            base_context_manager: context_manager,
            current_node: workflow_node.wf_node
          )
          result = manager.execute
          @evaluate_on = result[:evaluate_on]
          result[:should_break] ? build_loop_activites_and_return(@evaluate_on, execution_job_id, manager.base_context_manager) : resume_loop_parent_workflow(@evaluate_on, @doer)
          Rails.logger.info("[LoopCallbackExecutor] returning evaluate_on:: #{evaluate_on.inspect}, result: #{result[:evaluate_on]}")
          @evaluate_on
        end

        def set_thread_context
          super
          Current.wf_event_trigger_ids = args[:wf_event_trigger_ids]
          log_infos("#{Current.wf_event_trigger_ids}", %w[LOOP_CALLBACK PROCESSED_WORKFLOWS])
        end

        def clear_thread_context
          super
          Current.wf_event_trigger_ids = nil
        end

        def node_type
          :loop_block
        end

        def wf_trigger_event
          Current.wf_event_trigger_ids
        end

        def can_log_workflow_execution?
          false
        end

        def can_trigger_workflows?
          cascade_enabled?
        end

        def cascade_enabled?
          evaluate_on.present? && (args[:next_node].nil? || evaluate_on.non_blocking_approval_enabled?)
        end

        def persist_context_on_resume?
          false
        end
      end
    end
  end
end
