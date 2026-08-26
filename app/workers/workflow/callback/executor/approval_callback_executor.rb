# frozen_string_literal: true

module Workflow
  module Callback
    module Executor
      class ApprovalCallbackExecutor < Workflow::Callback::Executor::Base
        attr_reader :args, :evaluate_on, :doer, :user, :workflow, :is_global_workflow

        def initialize(args)
          @args = args
          @evaluate_on = find_record(args[:entity_type].constantize, args[:entity_id], 'EvaluateOn', account_id: Account.current.id)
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

        # :nocov:
        def execute_cascade_workflows
          return if @evaluate_on.nil?

          resume_linear_flow if liner_resumption?
          resume_next_iteration if !liner_resumption? && args[:next_iteration] && evaluate_on.instance_variable_get(:@loop_node_id).present? && evaluate_on.instance_variable_get(:@current_iteration).present? && !args[:loop_linear_resumption]
          resume_cascade_flow
          construct_approval_meta(@evaluate_on, true, 'APPROVAL_CALLBACK_EXECUTOR')
          save_evaluate_on(@evaluate_on)
        rescue => e
          NewRelic::Agent.notice_error(e)
          raise e
        end
        # :nocov:

        def iteration_completed?
          (args[:total_iteration].to_i - args[:current_iteration].to_i - 1) == 0
        end

        def liner_resumption?
          args[:linear_resumption] && (args[:subflow_node_id] || iteration_completed?) && !args[:skip_next_iteration]
        end

        def resume_linear_flow
          return unless (Account.current.er_subflows? && workflow.subflow?) || (Account.current.er_wf_loop_node? && workflow.loop_block?)

          log_infos("resuming linear flow for workflow: #{workflow.id}", %w[APPROVAL_CALLBACK RESUMING_LINEAR_FLOW])
          execution_job_id = get_exec_job_id
          trigger_event_key = workflow.subflow? ? get_trigger_event_data_key(execution_job_id) : get_loop_block_trigger_details(execution_job_id)
          trigger_event_data = BaseRedis.get_key(trigger_event_key)
          raise Workflow::Exceptions::Subflow::ParentTriggerEventContextNotPresent.new("execution_job_id: #{execution_job_id}, jid: #{Current.wf_jid}") if trigger_event_data.blank?

          parent_workflow_event = JSON.parse(trigger_event_data)
          log_infos("parent_workflow_event: #{parent_workflow_event}", %w[APPROVAL_CALLBACK RESUMING_LINEAR_FLOW])
          evaluate_on.instance_variable_set(:@parent_trigger_event_context, parent_workflow_event)
          @evaluate_on = resume_parent_workflow(evaluate_on, doer)
        end

        def resume_next_iteration
          return unless (Account.current.er_subflows? && workflow.subflow?) || (Account.current.er_wf_loop_node? && workflow.loop_block?)
          Rails.logger.info('[ApprovalCallbackExecutor] Next iteration required')
          current_iteration = evaluate_on.instance_variable_get(:@current_iteration)
          loop_node_id = evaluate_on.instance_variable_get(:@loop_node_id)

          workflow_node, loop_workflow, flow_root = fetch_workflow_and_nodes(loop_node_id)
          evaluate_on.instance_variable_set(:@current_iteration, current_iteration)

          execution_job_id = get_execution_job_id(@evaluate_on, loop_workflow.id, { tracker_method: :post_callback_trigger })
          context_manager = build_context_manager(flow_root)
          context_manager.load_context(@evaluate_on, flow_root.workflow.id)

          evaluate_on.instance_variable_set(:@current_iteration, current_iteration + 1)

          manager = build_loop_orchestrator(flow_root, context_manager, workflow_node, execution_job_id)
          result = manager.execute
          @evaluate_on = result[:evaluate_on]
          handle_resume_next_iteration_result(result, @evaluate_on, execution_job_id, manager.base_context_manager)
          Rails.logger.info("[ApprovalCallbackExecutor] returning evaluate_on:: #{evaluate_on.inspect}, result: #{result[:evaluate_on]}")
          @evaluate_on
        end

        private

        def fetch_workflow_and_nodes(loop_node_id)
          node_mapping = Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, wf_node_id: loop_node_id)
          workflow_node = node_mapping.node
          loop_workflow = node_mapping.workflow
          flow_root = workflow_node.event
          [workflow_node, loop_workflow, flow_root]
        end

        def build_context_manager(flow_root)
          klass = Workflow::Factories::ContextManagerFactory.get_manager(flow_root.workflow.workflow_type)
          klass.new(flow_root: flow_root, workflow: flow_root.workflow, evaluate_on: @evaluate_on)
        end

        def build_loop_orchestrator(flow_root, context_manager, workflow_node, execution_job_id)
          Workflow::LoopOrchestrator.new(
            flow_root: flow_root,
            workflow: flow_root.workflow,
            evaluate_on: @evaluate_on,
            doer: doer,
            execution_job_id: execution_job_id,
            base_context_manager: context_manager,
            current_node: workflow_node.wf_node
          )
        end

        def handle_resume_next_iteration_result(result, evaluate_on, execution_job_id, base_context_manager)
          if result[:should_break]
            build_loop_activites_and_return(evaluate_on, execution_job_id, base_context_manager)
          else
            resume_loop_parent_workflow(evaluate_on, @doer)
          end
        end

        def resume_cascade_flow
          return if @evaluate_on.blocked?

          log_infos("resuming cascade flow for workflow: #{workflow.id}", %w[APPROVAL_CALLBACK RESUMING_CASCADE_FLOW])
          workflow_id = resolve_workflow_id(workflow.id, evaluate_on)
          current_wf_data = load_event_context(workflow_id)
          return if current_wf_data.blank?

          log_infos("matched_workflows: #{current_wf_data['matched_workflows']}", %w[APPROVAL_CALLBACK WORKFLOWS_YET_TO_BE_PROCESSED])
          @evaluate_on = execute_untriggred_workflows(current_wf_data, @evaluate_on, is_global_workflow)
        end

        def get_exec_job_id
          raise_subflow_node_id_not_found if @evaluate_on.instance_variable_get(:@subflow_node_id).nil? && @evaluate_on.instance_variable_get(:@loop_node_id).nil?

          workflow_id = resolve_workflow_id(workflow.id, evaluate_on)
          execution_job_id = Workflow::ExecutionJobTracker.new(@evaluate_on, workflow_id, { tracker_method: 'resume_linear_flow' }).load_job_id
          raise Workflow::Exceptions::Common::JidException.new('execution_job_id is nil in approval callback executor') if execution_job_id.nil?

          execution_job_id
        end

        def raise_subflow_node_id_not_found
          raise Workflow::Exceptions::Subflow::SubflowNodeIdNotFound.new("workflow: #{workflow.id}, evaluate_on: #{@evaluate_on.id}, jid: #{Current.wf_jid}, source: 'APPROVAL_CALLBACK'")
        end

        def get_trigger_event_data_key(execution_job_id)
          Itil::RedisKeys::TRIGGER_EVENT_DATA % {
            execution_job_id: execution_job_id,
            evaluate_on_id: evaluate_on.id,
            subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id),
            current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
          }
        end

        def get_loop_block_trigger_details(execution_job_id)
          Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
            execution_job_id: execution_job_id,
            evaluate_on_id: evaluate_on.id,
            loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
            current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
          }
        end

        def set_thread_context
          super
          Current.wf_event_trigger_ids = args[:wf_event_trigger_ids]
          log_infos("#{Current.wf_event_trigger_ids}", %w[APPROVAL_CALLBACK PROCESSED_WORKFLOWS])
        end

        def clear_thread_context
          super
          Current.wf_event_trigger_ids = nil
        end

        def node_type
          :approval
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
