# frozen_string_literal: true
module Workflow
  module ContextManagers
    class SubflowContextManager < Base
      attr_reader :parent_workflow_event

      def initialize(flow_root:, workflow:, evaluate_on:, execution_job_id:)
        super(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on)
        @execution_job_id = execution_job_id
        @parent_workflow_event = get_parent_workflow_event
      end

      private

      def get_parent_workflow_event
        # subflow node's actions should be tracked as parent workflow's action
        trigger_event_context = JSON.parse(BaseRedis.get_key(get_trigger_event_data_key))
        flow_root_id = trigger_event_context['event_id']
        klass = trigger_event_context['flow_root_class'].constantize
        klass.find_by(id: flow_root_id, account_id: Account.current.id)
      end

      def get_trigger_event_data_key
        Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: execution_job_id,
          evaluate_on_id: evaluate_on.id,
          subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id),
          current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
        }
      end

      def load_execution_context
        if invisible?
          load_context_data(evaluate_on, workflow.id)
        else
          tracker = execution_job_tracker(evaluate_on, workflow.id)
          tracker.store_job_id(execution_job_id)
        end
      end

      def handle_next_event_context
        if @next_event && @next_event.invisible?
          handle_invisible_event_context
          evaluate_on.instance_variable_set(context_variable_name, {})
        else
          handle_default_context
        end
      end

      def handle_default_context
        BaseRedis.remove_key(Itil::RedisKeys::WF_EVENT_CONTEXT % {wf_jid: Current.wf_jid, workflow_id: workflow.id}) if Account.current.wf_seamless_exe?
      end

      def store_job_id_for_approval(evaluate_on)
        BaseRedis.add_to_hash(Itil::RedisKeys::WF_APPROVAL_JOB_IDS % { account_id: Account.current.id }, "#{evaluate_on.display_id}_#{evaluate_on.wf_event_id}", get_approval_job_id(evaluate_on)) if Current.wf_jid.present?
      end

      def get_approval_job_id(evaluate_on)
        loop_delimiter = Workflow::Constants::LOOP_APPROVAL_JOB_ID_DELIMITER
        job_id = "#{Current.wf_jid}#{Workflow::Constants::APPROVAL_JOB_ID_DELIMITER}#{evaluate_on.instance_variable_get(:@subflow_node_id)}"
        job_id = "#{job_id}#{loop_delimiter}#{evaluate_on.instance_variable_get(:@loop_node_id)}#{Workflow::Constants::APPROVAL_JOB_ID_DELIMITER}#{evaluate_on.instance_variable_get(:@current_iteration)}#{Workflow::Constants::APPROVAL_JOB_ID_DELIMITER}#{evaluate_on.instance_variable_get(:@total_iteration)}" if evaluate_on.instance_variable_get(:@loop_node_id).present? && evaluate_on.instance_variable_get(:@current_iteration).present?
        job_id
      end

      def get_current_event_name
        flow_root.is_a?(Workflow::WorkflowEvent) ? flow_root : parent_workflow_event
      end

      def collect_task_changes(evaluate_on)
        # Task workflow specific actions
        task_action_changes = collect_action_changes_data(evaluate_on, @actions_performed, workflow, @action_changes, evaluate_on.workflow_owner) if @actions_performed.present? && track_changes?(evaluate_on)

        if assoc_actions_performed.present?
          collect_assoc_action_changes(evaluate_on, task_action_changes)
        elsif task_action_changes.present?
          # Set update_task to Parent changes
          evaluate_on.system_changes = task_action_changes.deep_dup
          task_action_changes[:rule][:changes][:properties] = { title: evaluate_on.title, display_id: evaluate_on.human_display_id }
          task_action_changes[:rule][:changes] = { update_task: task_action_changes[:rule][:changes] }
          embed_changes(task_action_changes)
        end
      end

      def collect_assoc_action_changes(evaluate_on, task_action_changes)
        return unless track_changes?(evaluate_on.taskable)
        parent_changes = build_parent_changes(evaluate_on, task_action_changes)
        assign_or_embed_parent_changes(evaluate_on, task_action_changes, parent_changes)
      end

      def build_parent_changes(evaluate_on, task_action_changes)
        collect_action_changes_data(
          evaluate_on.taskable,
          assoc_actions_performed,
          workflow,
          assoc_action_changes,
          evaluate_on.workflow_owner,
          true
        )
      end

      def assign_or_embed_parent_changes(evaluate_on, task_action_changes, parent_changes)
        if task_action_changes.present?
          evaluate_on.system_changes = task_action_changes.deep_dup
          task_action_changes[:rule][:changes][:properties] = { title: evaluate_on.title, display_id: evaluate_on.human_display_id }
          parent_changes[:rule][:changes][:update_task] = task_action_changes[:rule][:changes]
          parent_changes[:rule][:properties] = task_action_changes[:rule][:properties]
        end
        embed_changes(parent_changes, true)
      end

      def collect_action_changes_data(act_on, actions_performed, workflow, action_changes, type, assoc_activity = false)
        subflow_execution_id = evaluate_on.instance_variable_get(:@current_subflow_execution_id)

        hsh = {
          automation: {
            type: type,
          },
          rule: {
            id: parent_workflow_event.workflow.id,
            name: parent_workflow_event.workflow.transformed_name,
            workspace_id: parent_workflow_event.workflow.workspace_id,
            properties: {
              current_event_name: get_current_event_name.label,
              subflow_info: {
                workflow_id: workflow.id,
                workflow_name: workflow.transformed_name,
                workspace_id: workflow.workspace_id,
                execution_id: subflow_execution_id
              }
            },
            changes: parse_system_changes(action_changes, act_on, actions_performed),
            meta: {
              approval_as_leaf: approval_as_leaf_node
            }
          }
        }
        hsh[:rule][:properties].update(waiting_event_names(act_on, workflow)) unless assoc_activity
        hsh
      end

      def approval_as_leaf_node
        # Pause parent workflow and resume after callback if subflow ends with approval node.
        if evaluate_on.approval_instance_check? && @next_event.nil?
          meta_info = evaluate_on.is_a?(Itil::ItTask) ? evaluate_on.taskable.approval_meta_info : evaluate_on.approval_meta_info
          meta_info[:linear_resumption] = true
          return true
        end
        false
      end

      def embed_changes(subflow_changes, update_assoc_action = false)
        subflow_execution_id = evaluate_on.instance_variable_get(:@current_subflow_execution_id)

        # Store subflow changes using unique execution identifier
        subflow_changes[:hidden_event_response] = flow_root.label if flow_root.invisible?
        existing_subflow_changes = evaluate_on.instance_variable_get(:@subflow_system_changes) || {}
        existing_subflow_changes[:subflow_assoc_actions] = (existing_subflow_changes[:subflow_assoc_actions] || update_assoc_action) if evaluate_on.is_a?(Itil::ItTask)
        existing_subflow_changes[subflow_execution_id] = subflow_changes
        evaluate_on.instance_variable_set(:@subflow_system_changes, existing_subflow_changes)

        # Also set a flag indicating this entity has subflow changes
        evaluate_on.instance_variable_set(:@has_subflow_changes, true)
      end

      def collect_action_changes
        collect_task_changes(evaluate_on) and return if evaluate_on.is_a?(Itil::ItTask)

        return unless @actions_performed.present? && track_changes?(evaluate_on)

        subflow_changes = collect_action_changes_data(evaluate_on, @actions_performed, workflow, @action_changes, evaluate_on.workflow_owner)
        embed_changes(subflow_changes)
      end
    end
  end
end
