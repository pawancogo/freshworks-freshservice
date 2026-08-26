# frozen_string_literal: true
module Workflow
  # LoopPassThroughService handles the execution of workflow nodes in a loop context.
  # It manages the iteration, node transitions, and special node handling (event, subflow, etc.)
  # during workflow execution, especially for looped subflows or repeated node execution.
  #
  # This service is typically used by workflow engines to process each iteration of a looped
  # workflow node, handling context management, break/continue logic, and parent workflow triggers.
  #
  # @example Basic usage
  #   service = Workflow::LoopPassThroughService.new(
  #     flow_root: flow_root,
  #     workflow: workflow,
  #     evaluate_on: evaluate_on,
  #     doer: doer,
  #     execution_job_id: execution_job_id,
  #     context_manager: context_manager,
  #     next_node_meta: { next_node: some_node },
  #     iterator_type: :for_each
  #   )
  #   result = service.execute
  #
  # @attr_reader [String] execution_job_id The job ID for the current workflow execution
  # @attr_reader [Hash] next_node_meta Metadata for the next node to execute (may be blank)
  # @attr_reader [Symbol, nil] iterator_type The type of iterator (e.g., :for_each, :do_while)
  class LoopPassThroughService < PassThroughService
    attr_reader :execution_job_id, :next_node_meta, :iterator_type

    # Initializes a new LoopPassThroughService.
    #
    # @param flow_root [Object] The root node or event for the workflow
    # @param workflow [Object] The workflow instance
    # @param evaluate_on [Object] The object being evaluated in the workflow
    # @param doer [Object, nil] The user or actor performing the workflow (optional)
    # @param execution_job_id [String] The job ID for this execution (required)
    # @param context_manager [Object] The context manager for workflow state
    # @param next_node_meta [Hash] Metadata for the next node (default: {})
    # @param iterator_type [Symbol, nil] The type of iterator (optional)
    def initialize(flow_root:, workflow:, evaluate_on:, doer: nil, execution_job_id:, context_manager: , next_node_meta: {}, iterator_type: nil)
      @execution_job_id = execution_job_id
      raise Workflow::Exceptions::Loop::JidException.new('execution_job_id is required') if execution_job_id.nil?
      super(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on, doer: doer)
      @context_manager = context_manager
      @next_node_meta = next_node_meta
      @iterator_type = iterator_type
    end

    # Executes the loop pass-through service, processing the current node and managing loop context.
    # Handles node transitions, break/continue logic, and parent workflow triggers as needed.
    #
    # @return [Hash] The result of the loop execution, including:
    #   - :should_break [Boolean] Whether the loop should break after this iteration
    #   - :evaluate_on [Object] The object being evaluated
    #   - :next_iteration [Boolean] Whether there is a next iteration
    def execute
      log_infos('LoopPassThroughService Starting')
      select_current_node
      log_infos("Current Node Selected #{@current_node}")
      curr_node_type = node_type(@current_node)
      log_infos('Triggering before call')
      context_manager.before_call
      special_node_encountered = false

      log_infos('Triggering Node Execution')
      special_node_encountered = execute_workflow_nodes(curr_node_type, special_node_encountered)

      set_action_executed_flag
      context_manager.load_loop_context
      set_iteration_flags
      should_break = determine_should_break(special_node_encountered)
      should_break = adjust_for_approval_resumption(should_break)

      log_infos('Triggering After call')
      context_manager.meta[:iteration_start] = evaluate_on.instance_variable_get(:@current_loop_execution_id) if context_manager.actions_performed.present? && context_manager.meta[:iteration_start].nil?
      context_manager.meta[:iteration_end] = true if context_manager.actions_performed.present? && !should_break && !evaluate_on.instance_variable_get(:@next_iteration)
      context_manager.after_call
      result = build_result(should_break)
      handle_result_side_effects(result)
      log_infos("LoopPassThroughService Completed #{result.inspect}")
      result
    rescue Workflow::Exceptions::Subflow::SubflowDataMismatch => e
      evaluate_on.instance_variable_set(:@parent_trigger_event_context, nil)
      context_manager.after_call
      raise e
    end

    private

    def select_current_node
      if next_node_meta.blank?
        @current_node = get_current_node
      else
        @current_node = next_node_meta[:next_node]
      end
    end

    def set_iteration_flags
      total_iteration = evaluate_on.instance_variable_get(:@total_iteration)
      current_iteration = evaluate_on.instance_variable_get(:@current_iteration)
      next_iteration = current_iteration < (total_iteration - 1)
      evaluate_on.instance_variable_set(:@next_iteration, next_iteration)
      ::Utils::TaggedLogger.info("message = Iteration Flags Set | total_iteration = #{total_iteration} | current_iteration = #{current_iteration} | next_iteration = #{next_iteration}", self.class.name, execution_job_id, sout: 1 )
    end

    def determine_should_break(special_node_encountered)
      total_iteration = evaluate_on.instance_variable_get(:@total_iteration)
      current_iteration = evaluate_on.instance_variable_get(:@current_iteration)
      next_iteration = current_iteration < (total_iteration - 1)
      if !evaluate_on.blocked?
        special_node_encountered && !next_iteration
      elsif evaluate_on.approval_instance_check?
        context_manager.meta[:iteration_end] ||= true if (total_iteration - current_iteration - 1).zero?
        true
      else
        special_node_encountered
      end
    end

    def adjust_for_approval_resumption(should_break)
      approval_node_resumption = Thread.current[:approval_node_resumption] && evaluate_on.instance_variable_get(:@approval_node_resumption)
      next_iteration = evaluate_on.instance_variable_get(:@next_iteration)
      Rails.logger.info("adjust_for_approval_resumption - should_break:: #{should_break}, next_iteration:: #{next_iteration},
        approval_node_resumption:: #{approval_node_resumption}, @approval_node_resumption:: #{evaluate_on.instance_variable_get(:@approval_node_resumption)},
        skip_next_iteration: #{Thread.current[:skip_next_iteration]}, thread_approval_node_resumption:: #{Thread.current[:approval_node_resumption]}")
      if !should_break && !next_iteration && approval_node_resumption && !Thread.current[:skip_next_iteration]
        evaluate_on.instance_variable_set(:@next_iteration, false)
        should_break = false
      elsif !should_break && next_iteration && approval_node_resumption && Thread.current[:skip_next_iteration]
        evaluate_on.instance_variable_set(:@next_iteration, false)
        should_break = true
      elsif !should_break && !next_iteration && approval_node_resumption && Thread.current[:skip_next_iteration]
        evaluate_on.instance_variable_set(:@next_iteration, false)
        should_break = true
      elsif should_break && next_iteration && Thread.current[:skip_next_iteration]
        evaluate_on.instance_variable_set(:@next_iteration, false)
      elsif should_break && next_iteration && evaluate_on.instance_variable_get(:@approval_node_resumption) && !Thread.current[:skip_next_iteration]
        evaluate_on.instance_variable_set(:@next_iteration, false)
      elsif !should_break && next_iteration && evaluate_on.instance_variable_get(:@approval_node_resumption) && !Thread.current[:skip_next_iteration]
        evaluate_on.instance_variable_set(:@next_iteration, false)
      elsif !should_break && next_iteration && Thread.current[:skip_next_iteration]
        evaluate_on.instance_variable_set(:@next_iteration, false)
        should_break = true
      elsif should_break && next_iteration && evaluate_on.blocked? && !evaluate_on.non_blocking_approval_enabled?
        evaluate_on.instance_variable_set(:@next_iteration, false)
      end
      should_break
    end

    def build_result(should_break)
      {
        should_break: should_break,
        evaluate_on: evaluate_on,
        next_iteration: evaluate_on.instance_variable_get(:@next_iteration)
      }
    end

    def handle_result_side_effects(result)
      if result[:should_break]
        evaluate_on.instance_variable_set(:@parent_trigger_event_context, nil)
        ::Utils::TaggedLogger.info("message = Hidden Node encountered | result = #{result.inspect}", self.class.name, execution_job_id, sout: 1 )
      elsif can_trigger_parent_wf?(result)
        key = context_manager.get_trigger_event_data_key
        value = BaseRedis.get_key(key)
        ::Utils::TaggedLogger.info("message = parent_trigger_event_context | key = #{key.inspect} | value = #{value.inspect}", self.class.name, execution_job_id, sout: 1 )
        evaluate_on.instance_variable_set(:@parent_trigger_event_context, JSON.parse(BaseRedis.get_key(context_manager.get_trigger_event_data_key)))
      end
    end

    def can_trigger_parent_wf?(result)
      !result[:should_break] && !result[:next_iteration]
    end

    # Executes workflow nodes until a special node is encountered or the end is reached.
    #
    # @param curr_node_type [Symbol]
    # @param special_node_encountered [Boolean]
    # @return [Boolean] whether a special node was encountered
    def execute_workflow_nodes(curr_node_type, special_node_encountered)
      until @current_node.nil?
        if curr_node_type.eql?(:event)
          log_infos('Hidden node encounter')
          handle_event_node
          special_node_encountered = true
          break
        elsif curr_node_type.eql?(:subflow)
          context_manager.store_parent_workflow_context
          log_infos('Subflow encounter')
          should_break, _evaluate_on = execute_subflow
          if should_break
            @action_executed = true
            context_manager.instance_variable_set(:@hidden_node_encountered, true)
            special_node_encountered = true
            context_manager.store_context_data(evaluate_on, workflow.id)
            subflow_next_event = @subflow_context_manager.instance_variable_get(:@next_event)
            context_manager.instance_variable_set(:@subflow_next_event, subflow_next_event) if subflow_next_event.present?
            break
          end
          evaluate_on.instance_variable_set(:@parent_trigger_event_context, nil)
          @current_node = next_node(@current_node)
          curr_node_type = node_type(@current_node)
        else
          execute_other_node(curr_node_type)
          curr_node_type = node_type(@current_node)
        end
      end
      special_node_encountered
    end

    # Executes a subflow node and manages subflow context.
    #
    # @return [Array(Boolean, Object)] should_break flag and evaluate_on
    def execute_subflow
      subflow_execution_id = generate_subflow_execution_id
      context_manager.add_action_performed({
                                             name: :subflow_executed,
                                             subflow_execution_id: subflow_execution_id,
                                             subflow_node: @current_node,
                                             counter: evaluate_on.instance_variable_get(:@current_iteration)
      })
      manager = build_subflow_manager(subflow_execution_id)
      set_subflow_instance_vars(subflow_execution_id)
      @action_executed = true
      result = manager.execute
      @subflow_context_manager = manager.sf_context_manager
      context_manager.remove_action_performed if !evaluate_on.instance_variable_get(:@has_subflow_changes)
      result
    end

    def generate_subflow_execution_id
      "#{@current_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"
    end

    def build_subflow_manager(subflow_execution_id)
      Workflow::SubflowPassThroughManager.new(
        flow_root: flow_root,
        workflow: workflow,
        evaluate_on: evaluate_on,
        doer: doer,
        execution_job_id: context_manager.send(:execution_job_tracker, evaluate_on, workflow.id).load_job_id,
        current_node: @current_node,
        context_selector: :@loop_block_meta
      )
    end

    def set_subflow_instance_vars(subflow_execution_id)
      evaluate_on.instance_variable_set(:@current_subflow_execution_id, subflow_execution_id)
      evaluate_on.instance_variable_set(:@subflow_node_id, flow_root.nodes.find_by(wf_node: @current_node).id)
    end
  end
end
