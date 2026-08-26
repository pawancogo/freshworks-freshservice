# frozen_string_literal: true
module Workflow
  module Executors
    class ActionExecutor < BaseExecutor
      include Va::ReaderNode
      ASSOC_MODULE_HASH = { associated_successor_tickets: :successor_tickets, associated_child_tickets: :minor_tickets, associated_tickets: :list_all_incidents, associated_problems: :list_problems, associated_changes: :list_changes }.freeze
      TASK_PARENT_MODULES = [:parent_ticket, :parent_problem, :parent_change, :parent_release]
      def execute_child_call
        trigger_actions
        [evaluate_on, next_node]
      end

      private

      def trigger_actions
        log_node_execution(node_type: :action, evaluate_on: evaluate_on, workflow: workflow, wf_node: current_node, event_id: id)
        target = node.data[:target].to_sym
        track_changes = track_changes?(evaluate_on)

        if associated_module_target?(target)
          trigger_actions_on_associated_objects(target)
        elsif task_parent_target?(target)
          trigger_actions_on_task_parent(target)
        else
          trigger_actions_on_main_object(track_changes)
        end
      end

      def trigger_actions_on_associated_module(target_objects, doer, actions, triggered_event, target_module, evaluate_on = nil)
        workflow_type = determine_workflow_type(target_module)

        target_objects.each do |target|
          setup_context_for_target(target, workflow_type, evaluate_on)
          store_node_context_associated_module(target, evaluate_on)
          set_iteration_context(target, evaluate_on) if Account.current.er_wf_loop_node? && evaluate_on.instance_variable_get(:@current_iteration).present?

          execute_actions_on_target(target, actions, doer, triggered_event, workflow_type)

          finalize_target_processing(target, workflow_type)
        end
      end

      private

      def set_iteration_context(target, evaluate_on)
        current_iteration = evaluate_on.instance_variable_get(:@current_iteration)
        target.instance_variable_set(:@current_iteration, current_iteration.to_i)
      end

      def associated_module_target?(target)
        ASSOC_MODULE_HASH.key?(target)
      end

      def task_parent_target?(target)
        TASK_PARENT_MODULES.include?(target)
      end

      def trigger_actions_on_associated_objects(target)
        target_objects = evaluate_on.safe_send(ASSOC_MODULE_HASH[target]).visible
        trigger_actions_on_associated_module(target_objects, doer, node.actions, @triggered_event, target, evaluate_on)
      end

      def trigger_actions_on_task_parent(target)
        target_objects = [evaluate_on.taskable]
        trigger_actions_on_associated_module(target_objects, doer, node.actions, @triggered_event, target, evaluate_on)
      end

      def trigger_actions_on_main_object(track_changes)
        enable_skip_lifecycle_validation_for_change

        node.actions.each do |action|
          execute_single_action(action, track_changes)
        end
      end

      def enable_skip_lifecycle_validation_for_change
        evaluate_on.skip_lifecycle_validation = true if evaluate_on.is_a?(Itil::Change)
      end

      def execute_single_action(action, track_changes)
        action.act_hash, skip_action = decode_node(action.act_hash, evaluate_on)

        log_infos("Current entity action - skip_action: #{skip_action}, act_hash: #{action.act_hash}")
        if skip_action
          log_skipped_action(action)
        else
          execute_action_and_track_changes(action, track_changes)
        end
      end

      def log_skipped_action(action)
        Rails.logger.info "INSIDE trigger_actions_with_itil action #{action.act_hash.inspect}, skipped this action as no lego record found matching this condition"
      end

      def execute_action_and_track_changes(action, track_changes)
        log_node_execution(node_type: :action_entry, evaluate_on: evaluate_on, workflow: workflow, wf_node: current_node, action: action.action_key, event_id: id)
        status = action.trigger(evaluate_on, doer, @triggered_event)
        return unless status && track_changes

        context_manager.add_action_performed(action.act_hash)
        context_manager.action_changes.update(action.external_attr[:rule].instance_variable_get(:@action_changes) || {})
      end

      def determine_workflow_type(target_module)
        case target_module
        when :associated_tickets
          workflow.module_type.eql?('change') ? Va::Config::CHANGE_WORKFLOW : Va::Config::PROBLEM_WORKFLOW
        when :associated_child_tickets, :associated_successor_tickets
          Va::Config::TICKET_WORKFLOW
        when :associated_changes
          Va::Config::RELEASE_WORKFLOW
        when :associated_problems
          workflow.module_type.eql?(Va::Config::CHANGE_MODULE_TYPE) ? Va::Config::CHANGE_WORKFLOW : nil
        when *TASK_PARENT_MODULES
          Va::Config::TASK_WORKFLOW
        end
      end

      def setup_context_for_target(target, workflow_type, evaluate_on)
        if workflow_type == Va::Config::TASK_WORKFLOW
          target.instance_variable_set(:@associated_evaluate_on, evaluate_on)
        elsif workflow_type
          setup_standard_workflow_context
        end
      end

      def setup_standard_workflow_context
        context_manager.assoc_action_changes = {}
        context_manager.assoc_actions_performed = []
      end

      def execute_actions_on_target(target, actions, doer, triggered_event, workflow_type)
        actions.each do |action|
          execute_action_on_target(target, action, doer, triggered_event, workflow_type)
        end
      end

      def execute_action_on_target(target, action, doer, triggered_event, workflow_type)
        duplicate_act_hash = action.act_hash.deep_dup
        action.act_hash, skip_action = decode_node(action.act_hash, target)

        log_infos("Associated entity action - skip_action: #{skip_action}, act_hash: #{action.act_hash}")
        if skip_action
          log_skipped_action(action)
        else
          execute_target_action(action, target, doer, triggered_event, workflow_type)
        end

        action.act_hash = duplicate_act_hash
      end

      def execute_target_action(action, target, doer, triggered_event, workflow_type)
        reset_action_changes_unless_task_workflow(action, workflow_type)
        status = action.trigger(target, doer, triggered_event)
        return unless status && workflow_type

        context_manager.assoc_actions_performed.push(action.act_hash)
        context_manager.assoc_action_changes.update(action.external_attr[:rule].instance_variable_get(:@action_changes) || {})
      end

      def reset_action_changes_unless_task_workflow(action, workflow_type)
        action.external_attr[:rule].instance_variable_set(:@action_changes, {}) unless workflow_type == Va::Config::TASK_WORKFLOW
      end

      def finalize_target_processing(target, workflow_type)
        target.changed_by_observer = true
        enable_skip_lifecycle_validation_for_target_change(target)

        if should_collect_system_changes?(target, workflow_type)
          target.system_changes = context_manager.safe_send(:collect_action_changes_data, target, context_manager.assoc_actions_performed, workflow,
            context_manager.assoc_action_changes, workflow_type, true)
        end

        target.save unless workflow_type == Va::Config::TASK_WORKFLOW
        sleep 1
      end

      def enable_skip_lifecycle_validation_for_target_change(target)
        target.skip_lifecycle_validation = true if target.is_a?(Itil::Change)
      end

      def should_collect_system_changes?(target, workflow_type)
        workflow_type &&
        workflow_type != Va::Config::TASK_WORKFLOW &&
        track_changes?(target) &&
        !context_manager.assoc_actions_performed.empty?
      end
    end
  end
end
