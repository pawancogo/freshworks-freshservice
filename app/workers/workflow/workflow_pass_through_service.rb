# frozen_string_literal: true
module Workflow
  class WorkflowPassThroughService < PassThroughService
    def initialize(flow_root:, workflow:, evaluate_on:, doer: nil)
      super(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on, doer: doer)
      @context_manager = Workflow::Factories::ContextManagerFactory.create(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on)
    end

    private

    def execute_workflow_nodes(curr_node_type)
      until @current_node.nil?
        if curr_node_type.eql?(:event)
          log_infos('Hidden node encounter')
          handle_event_node
          break
        elsif curr_node_type.eql?(:subflow)
          log_infos('Subflow encountered')
          context_manager.store_parent_workflow_context
          should_break, _evaluate_on = execute_subflow
          if should_break
            @action_executed = true
            context_manager.instance_variable_set(:@hidden_node_encountered, true)
            break
          end
          evaluate_on.instance_variable_set(:@parent_trigger_event_context, nil)
          @current_node = next_node(@current_node)
          curr_node_type = node_type(@current_node)
        elsif curr_node_type.eql?(:loop_block)
          log_infos('Loop encountered')
          clear_loop_block_meta(evaluate_on)
          context_manager.store_parent_workflow_context
          result = execute_loop
          evaluate_on = result[:evaluate_on]
          if result[:should_break]
            @action_executed = true
            context_manager.instance_variable_set(:@hidden_node_encountered, true)
            context_manager.instance_variable_set(:@pop_workflow_ends, true)
            break
          end
          evaluate_on.instance_variable_set(:@parent_trigger_event_context, nil)
          evaluate_on.instance_variable_set(:@current_iteration, nil)
          evaluate_on.instance_variable_set(:@total_iteration, nil)
          evaluate_on.instance_variable_set(:@next_iteration, nil)
          clear_loop_block_meta(evaluate_on)
          @current_node = next_node(@current_node)
          curr_node_type = node_type(@current_node)
        else
          execute_other_node(curr_node_type)
          curr_node_type = node_type(@current_node)
        end
      end
    end

    def get_current_node
      if evaluate_on.instance_variable_get(:@parent_trigger_event_context)
        current_node = evaluate_on.instance_variable_get(:@parent_trigger_event_context)['current_node']
        log_infos("Resuming from parent_trigger_event_context. Current node: #{current_node}")
        next_node(current_node)
      else
        super
      end
    end

    def execute_subflow
      clear_context_variables(evaluate_on)
      # Generate unique execution identifier for this specific subflow execution
      subflow_execution_id = "#{@current_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"
      log_infos("Subflow Execution ID for activities #{subflow_execution_id}")

      context_manager.add_action_performed({
                                             name: :subflow_executed,
                                             subflow_execution_id: subflow_execution_id,
                                             subflow_node: @current_node
      })

      manager = Workflow::SubflowPassThroughManager.new(
        flow_root: flow_root,
        workflow: workflow,
        evaluate_on: evaluate_on,
        doer: doer,
        execution_job_id: context_manager.send(:execution_job_tracker, evaluate_on, workflow.id).load_job_id,
        current_node: @current_node
      )

      # Store the subflow execution identifier for later use
      evaluate_on.instance_variable_set(:@current_subflow_execution_id, subflow_execution_id)
      evaluate_on.instance_variable_set(:@subflow_node_id, flow_root.nodes.find_by(wf_node: @current_node).id)

      @action_executed = true
      result = manager.execute
      context_manager.remove_action_performed if !evaluate_on.instance_variable_get(:@has_subflow_changes)
      result
    end

    def execute_loop
      clear_context_variables(evaluate_on)
      context_data = evaluate_on.instance_variable_get(:@workflow_meta)
      loop_block_data = evaluate_on.instance_variable_get(:@loop_block_meta) || {}
      updated_context_data = context_data.present? ? loop_block_data.deep_merge!(context_data) : loop_block_data
      evaluate_on.instance_variable_set(:@loop_block_meta, updated_context_data)
      manager = Workflow::LoopOrchestrator.new(
        flow_root: flow_root,
        workflow: flow_root.workflow,
        evaluate_on: evaluate_on,
        doer: doer,
        execution_job_id: context_manager.send(:execution_job_tracker, evaluate_on, workflow.id).load_job_id,
        current_node: @current_node,
        base_context_manager: context_manager
      )

      # Store the loop execution identifier for later use
      evaluate_on.instance_variable_set(:@loop_node_id, flow_root.nodes.find_by(wf_node: @current_node).id)

      @action_executed = true
      result = manager.execute
      result
    end

    def clear_loop_block_meta(evaluate_on)
      evaluate_on.instance_variable_set(:@loop_block_meta, nil)
    end

    def clear_context_variables(evaluate_on)
      evaluate_on.instance_variable_set(:@current_iteration, nil)
      evaluate_on.instance_variable_set(:@total_iteration, nil)
      evaluate_on.instance_variable_set(:@next_iteration, nil)
      evaluate_on.instance_variable_set(:@loop_node_id, nil)
      evaluate_on.instance_variable_set(:@subflow_node_id, nil)
      evaluate_on.instance_variable_set(:@approval_node_resumption, nil)
    end
  end
end
