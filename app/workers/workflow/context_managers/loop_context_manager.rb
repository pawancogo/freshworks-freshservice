# frozen_string_literal: true
module Workflow
  module ContextManagers
    class LoopContextManager < SubflowContextManager
      attr_reader :parent_workflow_event, :subflow_next_event
      attr_accessor :meta

      def initialize(flow_root:, workflow:, evaluate_on:, execution_job_id:)
        super(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on, execution_job_id: execution_job_id)
        @execution_job_id = execution_job_id
        @parent_workflow_event = get_parent_workflow_event
        @subflow_next_event = nil
        @meta = {}
      end

      def clean_up_instances
        @action_changes = {}
        @actions_performed = []
        @assoc_action_changes = {}
        @assoc_actions_performed = []
        @action_failed = false
        @next_event = nil
      end

      def load_loop_context
        tracker = execution_job_tracker(evaluate_on, workflow.id)
        tracker.store_job_id(execution_job_id)
        context_data = load_context_data_if_exists(evaluate_on, workflow.id) || {}
        memory_context_data = retrieve_node_context(evaluate_on) || {}
        context_data = context_data.merge(memory_context_data)
        update_parent_wf_context(context_data)
      end

      def get_trigger_event_data_key
        Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
          execution_job_id: execution_job_id,
          evaluate_on_id: evaluate_on.id,
          loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
          current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
        }
      end

      private

      def get_parent_workflow_event
        trigger_event_context = JSON.parse(BaseRedis.get_key(get_trigger_event_data_key))
        flow_root_id = trigger_event_context['event_id']
        klass = trigger_event_context['flow_root_class'].constantize
        klass.find_by(id: flow_root_id, account_id: Account.current.id)
      end

      def load_execution_context
        if invisible?
          load_loop_context
        else
          load_loop_context
        end
      end

      def handle_next_event_context
        if @next_event && @next_event.invisible?
          handle_invisible_event_context
          evaluate_on.instance_variable_set(context_variable_name, {})
        elsif @hidden_node_encountered
          store_parent_workflow_context
        else
          handle_default_context
        end
        # evaluate_on.instance_variable_set(context_variable_name, {})
      end

      def update_parent_wf_context(context_data)
        file_name = Workflow::FunctionalDataUtil::CONTEXT_DATA_FILE_NAME % { job_id: execution_job_id }
        context_data.deep_merge!(context_data(file_name))
        Rails.logger.info("update_parent_wf_context:: keys:: #{context_data.keys}")
        evaluate_on.instance_variable_set(:@loop_block_meta, context_data)
      end

      def handle_default_context
        BaseRedis.remove_key(Itil::RedisKeys::WF_EVENT_CONTEXT % {wf_jid: Current.wf_jid, workflow_id: workflow.id}) if Account.current.wf_seamless_exe?
      end

      def store_job_id_for_approval(evaluate_on)
        BaseRedis.add_to_hash(Itil::RedisKeys::WF_APPROVAL_JOB_IDS % { account_id: Account.current.id }, "#{evaluate_on.display_id}_#{evaluate_on.wf_event_id}", get_approval_job_id(evaluate_on)) if Current.wf_jid.present?
      end

      def get_approval_job_id(evaluate_on)
        delimiter = Workflow::Constants::APPROVAL_JOB_ID_DELIMITER
        loop_node_id = evaluate_on.instance_variable_get(:@loop_node_id)
        current_itr = evaluate_on.instance_variable_get(:@current_iteration)
        total_itr = evaluate_on.instance_variable_get(:@total_iteration)
        "#{Current.wf_jid}#{delimiter}#{loop_node_id}#{delimiter}#{current_itr}#{delimiter}#{total_itr}"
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
        else
          evaluate_on.system_changes = parent_changes.deep_dup
        end
        embed_changes(parent_changes, true)
      end

      def collect_action_changes_data(act_on, actions_performed, workflow, action_changes, type, assoc_activity = false)
        loop_execution_id = evaluate_on.instance_variable_get(:@current_loop_execution_id)
        hsh = build_action_changes_hash(act_on, actions_performed, workflow, action_changes, type, loop_execution_id, assoc_activity)
        hsh[:rule][:properties].update(waiting_event_names(act_on, workflow)) unless assoc_activity
        hsh
      end

      def build_action_changes_hash(act_on, actions_performed, workflow, action_changes, type, loop_execution_id, assoc_activity)
        {
          automation: {
            type: type,
          },
          rule: {
            id: parent_workflow_event.workflow.id,
            name: parent_workflow_event.workflow.transformed_name,
            workspace_id: parent_workflow_event.workflow.workspace_id,
            properties: build_action_properties(evaluate_on, workflow, loop_execution_id),
            changes: parse_system_changes(action_changes.dup, act_on, actions_performed.dup),
            meta: { approval_as_leaf: approval_as_leaf_node }
          }
        }
      end

      def build_action_properties(act_on, workflow, loop_execution_id)
        {
          current_event_name: get_current_event_name.label,
          loop_info: {
            execution_id: loop_execution_id,
            iteration_start: meta[:iteration_start].present? && meta[:iteration_start].eql?(loop_execution_id),
            iteration_end: meta[:iteration_end].present?,
            current_iteration: act_on.instance_variable_get(:@current_iteration),
            total_iteration: act_on.instance_variable_get(:@total_iteration),
            node_label: Workflow::WorkflowNodeMapping.find_by(subflow_id: @flow_root.workflow.id).node.label,
            meta: loop_meta_changes(act_on)
          }
        }
      end

      def approval_as_leaf_node
        # Pause parent workflow and resume after callback if subflow ends with approval node.
        if evaluate_on.approval_instance_check? && @next_event.nil? && @subflow_next_event.nil?
          meta_info = evaluate_on.is_a?(Itil::ItTask) ? evaluate_on.taskable.approval_meta_info : evaluate_on.approval_meta_info
          meta_info[:linear_resumption] = true
          return true
        end
        false
      end

      def loop_meta_changes(act_on)
        return {} unless act_on.instance_variable_get(:@has_subflow_changes)

        subflow_execution_ids = actions_performed.filter_map { |action| action[:subflow_execution_id] if action[:name].eql?(:subflow_executed) }
        return {} if subflow_execution_ids.blank?

        subflow_events = []
        hidden_responses = []
        sf_approval_as_leaf = false

        act_on.instance_variable_get(:@subflow_system_changes).each do |key, value|
          next unless subflow_execution_ids.include?(key) && value.is_a?(Hash)

          waiting_events = value.dig(:rule, :properties, :waiting_event_names)
          subflow_events.concat(waiting_events) if waiting_events.present?

          hidden_response = value[:hidden_event_response]
          hidden_responses << hidden_response if hidden_response.present?

          sf_approval_as_leaf = value.dig(:rule, :meta, :approval_as_leaf)
        end

        result = {}
        result[:subflow] = {}
        result[:subflow][:waiting_event_names] = subflow_events if subflow_events.present?
        result[:subflow][:hidden_event_response] = hidden_responses if hidden_responses.present?
        sf_approval_as_leaf && result[:subflow][:sf_approval_as_leaf] = sf_approval_as_leaf

        result[:subflow].present? ? result : {}
      end

      def embed_changes(loop_changes, update_assoc_action = false)
        loop_execution_id = evaluate_on.instance_variable_get(:@current_loop_execution_id)

        # Store loop changes using unique execution identifier
        loop_changes[:hidden_event_response] = flow_root.label if flow_root.invisible?
        existing_loop_changes = evaluate_on.instance_variable_get(:@loop_system_changes) || {}
        existing_loop_changes[:loop_assoc_actions] = (existing_loop_changes[:loop_assoc_actions] || update_assoc_action) if evaluate_on.is_a?(Itil::ItTask)
        existing_loop_changes[loop_execution_id] = loop_changes
        evaluate_on.instance_variable_set(:@loop_system_changes, existing_loop_changes)

        # Also set a flag indicating this entity has loop changes
        evaluate_on.instance_variable_set(:@has_loop_changes, true)
      end

      def collect_action_changes
        collect_task_changes(evaluate_on) and return if evaluate_on.is_a?(Itil::ItTask)

        return unless @actions_performed.present? && track_changes?(evaluate_on)

        loop_changes = collect_action_changes_data(evaluate_on, @actions_performed, workflow, @action_changes, evaluate_on.workflow_owner)
        embed_changes(loop_changes)
      end
    end
  end
end
