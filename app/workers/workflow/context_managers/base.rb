# frozen_string_literal: true
module Workflow
  module ContextManagers
    class Base
      include Workflow::FunctionalDataUtil
      include Workflow::FunctionalNodesUtil
      include Enrichment::ActivityServices::Helper
      include Concerns::WorkflowNodeLogging
      attr_reader :flow_root, :workflow, :evaluate_on, :execution_job_id, :action_changes, :actions_performed
      attr_accessor :assoc_action_changes, :assoc_actions_performed

      def initialize(flow_root:, workflow:, evaluate_on:)
        @flow_root = flow_root # event/fragment
        @workflow = workflow
        @evaluate_on = evaluate_on
        @action_changes = {}
        @actions_performed = []
        @assoc_action_changes = {}
        @assoc_actions_performed = []
        @action_failed = false
        @next_event = nil
      end

      def before_call
        clear_wf_event_id_if_resuming
        load_execution_context
        flow_root.instance_variable_set(:@action_changes, {})
        flow_root.instance_variable_set(:@actions_performed, [])
      end

      def after_call
        handle_next_event_context
        clear_context_if_needed
        collect_action_changes
      end

      def set_action_failed(failed)
        @action_failed = failed
      end

      def add_action_performed(action)
        @actions_performed << action
      end

      def remove_action_performed
        @actions_performed.pop
      end

      def add_action_change(key, change)
        @action_changes ||= {}
        @action_changes[key] ||= []
        if change.kind_of?(Array)
          @action_changes[key].concat(change)
        else
          @action_changes[key].push(change)
        end
      end

      def failed_actions_performed(actions_performed)
        @actions_performed.push(actions_performed)
      end

      def store_parent_workflow_context
        # For subflows, we need to store the context of the parent workflow
        store_context_data(evaluate_on, workflow.id)
        remove_instance_variable(:@hidden_node_encountered) if defined?(@hidden_node_encountered)
      end

      # Collects and merges action changes for the current context, including loop and subflow changes.
      #
      # @return [void]
      def collect_action_changes
        collect_task_changes(evaluate_on) and return if evaluate_on.is_a?(Itil::ItTask)

        return unless @actions_performed.present? && track_changes?(evaluate_on)

        parent_changes = collect_action_changes_data(evaluate_on, @actions_performed, workflow, @action_changes, evaluate_on.workflow_owner)
        merged_changes = parent_changes

        merged_changes = merge_loop_changes_if_present(merged_changes)
        merged_changes = merge_subflow_changes_if_present(merged_changes)

        evaluate_on.system_changes = merged_changes
        clear_loop_and_subflow_instance_vars
      end

      private

      def clear_wf_event_id_if_resuming
        # clearing wf_event_id once a workflow resumes from a waiting event
        # In case of approval waiting event then it should be either approved or rejected.
        return unless flow_root.id == evaluate_on.wf_event_id && (!approval_event? || flow_root.approved_or_rejected_event?(evaluate_on))

        ::Utils::TaggedLogger.info("message = Clearing wf_event_id | wf_event_id = #{evaluate_on.wf_event_id} | id = #{flow_root.id}", self.class.name, sout: 1 )
        evaluate_on.wf_event_id = nil
      end

      def initialize_action_tracking
        @action_changes = {}
        @actions_performed = []
      end

      def handle_next_event_context
        # this is to store/clear the context of workflow stuff like reader/orchestration context
        if @next_event && @next_event.invisible?
          handle_invisible_event_context
        elsif @hidden_node_encountered
          store_parent_workflow_context
        else
          handle_default_context
        end
        evaluate_on.instance_variable_set(context_variable_name, {})
      end

      def handle_invisible_event_context
        store_job_id_for_approval(evaluate_on) if should_store_approval_job?
        evaluate_on.wf_event_id = nil if should_clear_failed_action?
        store_context_data(evaluate_on, workflow.id)
      end

      def handle_default_context
        clear_context_data(evaluate_on, workflow.id)
        BaseRedis.remove_key(Itil::RedisKeys::WF_EVENT_CONTEXT % {wf_jid: Current.wf_jid, workflow_id: workflow.id}) if Account.current.wf_seamless_exe?
      end

      def should_store_approval_job?
        @next_event.approval_event? && (!Account.current.parallel_approvals? || (Account.current.parallel_approvals? && !Account.current.er_nonblocking_approvals?))
      end

      def should_clear_failed_action?
        @action_failed && evaluate_on.wf_event_id.eql?(@next_event.id)
      end

      def clear_context_if_needed
        # clearing JOB ID when approval event is the current node.
        clear_job_id_for_approval(evaluate_on) if approval_event? && (!Account.current.parallel_approvals? || (Account.current.parallel_approvals? && !Account.current.er_nonblocking_approvals?))
      end

      def collect_task_changes(evaluate_on)
        # Task workflow specific actions
        task_action_changes = collect_action_changes_data(evaluate_on, @actions_performed, workflow, @action_changes, evaluate_on.workflow_owner) if @actions_performed.present? && track_changes?(evaluate_on)

        if assoc_actions_performed.present?
          collect_assoc_action_changes(evaluate_on, task_action_changes)
        elsif task_action_changes.present?
          evaluate_on.taskable.save if subflow_assoc_actions_performed || loop_assoc_actions_performed
          # Set update_task to Parent changes
          evaluate_on.system_changes = task_action_changes.deep_dup
          task_action_changes[:rule][:changes][:properties] = { title: evaluate_on.title, display_id: evaluate_on.human_display_id }
          task_action_changes[:rule][:changes] = { update_task: task_action_changes[:rule][:changes] }
          collect_task_subflow_changes(task_action_changes)
        end
      end

      def collect_assoc_action_changes(evaluate_on, task_action_changes)
        if track_changes?(evaluate_on.taskable)
          parent_changes = collect_action_changes_data(evaluate_on.taskable, assoc_actions_performed, workflow, assoc_action_changes, evaluate_on.workflow_owner, true)
          # Append update_task to Parent changes
          if task_action_changes.present?
            evaluate_on.system_changes = task_action_changes.deep_dup
            task_action_changes[:rule][:changes][:properties] = { title: evaluate_on.title, display_id: evaluate_on.human_display_id }
            parent_changes[:rule][:changes][:update_task] = task_action_changes[:rule][:changes]
            parent_changes[:rule][:properties] = task_action_changes[:rule][:properties]
          else
            evaluate_on.system_changes = parent_changes.deep_dup
          end
          collect_task_subflow_changes(parent_changes)
        end
        evaluate_on.taskable.save
      end

      def subflow_assoc_actions_performed
        evaluate_on.instance_variable_get(:@has_subflow_changes) && evaluate_on.instance_variable_get(:@subflow_system_changes)[:subflow_assoc_actions]
      end

      def loop_assoc_actions_performed
        evaluate_on.instance_variable_get(:@has_loop_changes) && evaluate_on.instance_variable_get(:@loop_system_changes)[:loop_assoc_actions]
      end

      def collect_task_subflow_changes(parent_changes)
        return collect_task_loop_changes(parent_changes) if evaluate_on.instance_variable_get(:@has_loop_changes)

        if evaluate_on.instance_variable_get(:@has_subflow_changes)
          subflow_changes = evaluate_on.instance_variable_get(:@subflow_system_changes)
          merged_changes = merge_subflow_changes(parent_changes, subflow_changes)
          evaluate_on.taskable_system_changes ||= []
          evaluate_on.taskable_system_changes << merged_changes

          evaluate_on.instance_variable_set(:@subflow_system_changes, nil)
          evaluate_on.instance_variable_set(:@has_subflow_changes, nil)
          evaluate_on
        else
          evaluate_on.taskable_system_changes ||= []
          evaluate_on.taskable_system_changes << parent_changes
        end
      end

      def collect_task_loop_changes(parent_changes)
        loop_changes = evaluate_on.instance_variable_get(:@loop_system_changes)
        merged_changes = merge_loop_changes(parent_changes, loop_changes)
        merged_changes = merge_subflow_changes_if_present(merged_changes)
        evaluate_on.taskable_system_changes ||= []
        evaluate_on.taskable_system_changes << merged_changes

        evaluate_on.instance_variable_set(:@loop_system_changes, nil)
        evaluate_on.instance_variable_set(:@has_loop_changes, nil)
        evaluate_on.instance_variable_set(:@subflow_system_changes, nil)
        evaluate_on.instance_variable_set(:@has_subflow_changes, nil)
        evaluate_on
      end

      def collect_action_changes_data(act_on, actions_performed, workflow, action_changes, type, assoc_activity = false)
        hsh = {
          automation: {
            type: type,
          },
          rule: {
            id: workflow.id,
            name: workflow.transformed_name,
            workspace_id: workflow.workspace_id,
            properties: {
              current_event_name: flow_root.label
            },
            changes: parse_system_changes(action_changes, act_on, actions_performed)
          }
        }
        hsh[:rule][:properties].update(waiting_event_names(act_on, workflow)) unless assoc_activity
        hsh[:rule][:pop_workflow_ends] = instance_variable_get(:@pop_workflow_ends)
        hsh
      end

      def waiting_event_names(act_on, workflow)
        event_id = @next_event&.id
        hsh = {}
        if event_id.present?
          label = workflow.events.find(event_id).try(:label)
          hsh.update({ waiting_event_names: [label] })
        end
        hsh
      end

      def store_job_id_for_approval(evaluate_on)
        BaseRedis.add_to_hash(Itil::RedisKeys::WF_APPROVAL_JOB_IDS % { account_id: Account.current.id }, "#{evaluate_on.display_id}_#{evaluate_on.wf_event_id}", Current.wf_jid) if Current.wf_jid.present?
      end

      def clear_job_id_for_approval(evaluate_on)
        ::Utils::TaggedLogger.info('Clearing job id for approval', evaluate_on.id, evaluate_on.display_id, flow_root.id)
        BaseRedis.hdel(Itil::RedisKeys::WF_APPROVAL_JOB_IDS % { account_id: Account.current.id }, "#{evaluate_on.display_id}_#{flow_root.id}")
      end

      def approval_event?
        flow_root.respond_to?(:approval_event?) && flow_root.approval_event?
      end

      def invisible?
        flow_root.respond_to?(:invisible?) && flow_root.invisible?
      end

      def track_changes?(_object)
        return (_object.taskable_type.eql?('Helpdesk::Ticket') || _object.taskable_type.eql?('Itil::Change') || _object.taskable_type.eql?('Itil::Problem')) if _object.is_a?(Itil::ItTask)
        (_object.is_a?(Helpdesk::Ticket) || _object.is_a?(Itil::Change) || _object.is_a?(Itil::Problem)) || _object.is_a?(Cmdb::ConfigItem)
      end

      def merge_subflow_changes(parent_changes, subflow_changes_collection)
        return parent_changes unless subflow_changes_collection

        merged_changes = parent_changes
        merged_changes[:rule][:subflow_changes] = []

        # Process each subflow execution separately
        subflow_changes_collection.each do |execution_id, subflow_changes|
          next if execution_id.eql?(:subflow_assoc_actions)

          if subflow_changes[:rule] && subflow_changes[:rule][:changes]
            subflow_data = {
              execution_id: execution_id,
              subflow_info: subflow_changes[:rule][:properties][:subflow_info],
              changes: subflow_changes[:rule][:changes],
              meta: subflow_changes[:rule][:meta],
              waiting_event_names: subflow_changes[:rule][:properties][:waiting_event_names],
              hidden_event_response: subflow_changes[:hidden_event_response]
            }
            merged_changes[:rule][:subflow_changes] << subflow_data
          end
        end

        merged_changes
      end

      def merge_loop_changes(parent_changes, loop_changes_collection)
        return parent_changes unless loop_changes_collection

        merged_changes = parent_changes
        merged_changes[:rule][:loop_changes] = []

        # Process each subflow execution separately
        loop_changes_collection.each do |execution_id, loop_changes|
          next if execution_id.eql?(:loop_assoc_actions)

          if loop_changes[:rule] && loop_changes[:rule][:changes]
            loop_data = {
              execution_id: execution_id,
              loop_info: loop_changes[:rule][:properties][:loop_info],
              changes: loop_changes[:rule][:changes],
              waiting_event_names: loop_changes[:rule][:properties][:waiting_event_names],
              hidden_event_response: loop_changes[:hidden_event_response]
            }
            merged_changes[:rule][:loop_changes] << loop_data
          end
        end

        merged_changes
      end

      def merge_loop_changes_if_present(merged_changes)
        if evaluate_on.instance_variable_get(:@has_loop_changes)
          loop_changes = evaluate_on.instance_variable_get(:@loop_system_changes)
          merged_changes = merge_loop_changes(merged_changes, loop_changes)
        end
        merged_changes
      end

      def merge_subflow_changes_if_present(merged_changes)
        if evaluate_on.instance_variable_get(:@has_subflow_changes)
          subflow_changes = evaluate_on.instance_variable_get(:@subflow_system_changes)
          merged_changes = merge_subflow_changes(merged_changes, subflow_changes)
        end
        merged_changes
      end

      def clear_loop_and_subflow_instance_vars
        evaluate_on.instance_variable_set(:@loop_system_changes, nil)
        evaluate_on.instance_variable_set(:@has_loop_changes, nil)
        evaluate_on.instance_variable_set(:@subflow_system_changes, nil)
        evaluate_on.instance_variable_set(:@has_subflow_changes, nil)
      end
    end
  end
end
