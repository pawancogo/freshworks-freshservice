# frozen_string_literal: true

module Workflow
  module IterationStrategies
    # == Workflow::IterationStrategies::DoWhile
    #
    # Implements a do-while loop strategy that executes at least once and continues
    # based on an exit condition and a maximum iteration count. No collection is used.
    # Inherits shared logic from Workflow::IterationStrategies::Base.
    class DoWhile < Base
      attr_reader :loop_data

      def initialize(flow_root:, workflow:, evaluate_on:, doer: nil, execution_job_id: nil, subflow_def:, node: nil, context_manager: nil, base_context_manager: nil, collection: [])
        super(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on, doer: doer, execution_job_id: execution_job_id, subflow_def: subflow_def, node: node, context_manager: context_manager, base_context_manager: base_context_manager)
        @loop_data = subflow_def.loop_data.with_indifferent_access
      end

      def execute
        idx = start_from || 0
        set_iteration_vars(idx)
        log_iteration_invoked(idx)
        begin
          result = catch(:break_iteration) do
            do_while_loop(idx)
          end
          log_hidden_event(result)
          result
        rescue => e
          ::Utils::TaggedLogger.info("Fatal error in DoWhile#execute: #{e.message}", self.class.name, execution_job_id, sout: 1)
          raise
        end
      end

      private

      def do_while_loop(idx)
        loop do
          context_manager.clean_up_instances
          update_current_iteration(idx)
          loop_execution_id = generate_loop_execution_id(idx)
          set_loop_execution_id(loop_execution_id)
          log_action_performed(idx, loop_execution_id)
          ::Utils::TaggedLogger.info("message = DoWhile Iteration Started | counter = #{idx}", self.class.name, execution_job_id, sout: 1 )
          result = execute_loop_service
          base_context_manager.remove_action_performed unless context_manager.actions_performed.present? || context_manager.assoc_actions_performed.present?
          begin
            if should_continue?(idx)
              ::Utils::TaggedLogger.info("message = DoWhile Iteration Continued | counter = #{idx} | result = #{result.inspect}", self.class.name, execution_job_id, sout: 1 )
              schedule_next_iteration(result, evaluate_on)
              ::Utils::TaggedLogger.info("message = DoWhile Iteration Completed | counter = #{idx} | result = #{result.inspect}", self.class.name, execution_job_id, sout: 1 )
            else
              ::Utils::TaggedLogger.info("message = DoWhile Iteration Exited | counter = #{idx} | result = #{result.inspect}", self.class.name, execution_job_id, sout: 1 )
              throw :break_iteration, result
            end
          ensure
            evaluate_on.instance_variable_set(:@loop_block_meta, {}) # Clear loop context for next iteration
          end
        end
      end

      def log_iteration_invoked(idx)
        ::Utils::TaggedLogger.info("message = DoWhile Iteration Invoked | start_index = #{idx} | user_max_iterations = #{loop_data[:attempts]} | system_max_iterations = #{self.class::MAX_ITERATION_COUNT} | effective_max_iterations = #{max_iteration}", self.class.name, execution_job_id, sout: 1 )
      end

      def set_iteration_vars(current)
        evaluate_on.instance_variable_set(:@total_iteration, max_iteration.to_i)
        evaluate_on.instance_variable_set(:@current_iteration, current.to_i)
        next_iteration = current.to_i < (max_iteration.to_i - 1)
        evaluate_on.instance_variable_set(:@next_iteration, next_iteration)
        ::Utils::TaggedLogger.info("message = Iteration Vars Set | total_iteration = #{max_iteration} | current_iteration = #{current} | next_iteration = #{next_iteration}", self.class.name, execution_job_id, sout: 1 )
      end

      def update_current_iteration(current)
        evaluate_on.instance_variable_set(:@current_iteration, current.to_i)
      end

      def start_from
        evaluate_on.instance_variable_get(:@current_iteration).to_i
      end

      def should_continue?(idx)
        idx < (max_iteration - 1) && !exit_condition_matched?
      end

      def exit_condition_matched?
        exit_condition_executor = Workflow::Executors::ExitConditionExecutor.new({ evaluate_on: evaluate_on, workflow: workflow, context_manager: context_manager, subflow_def: subflow_def, execution_job_id: execution_job_id })
        return false if exit_condition_executor.condition_obj.blank?
        ::Utils::TaggedLogger.info("message = DoWhile Exit Condition | condition_obj = #{exit_condition_executor.condition_obj.inspect}", self.class.name, execution_job_id, sout: 1 )
        matched = exit_condition_executor.evaluate
        ::Utils::TaggedLogger.info("message = DoWhile Exit Condition | isMatched = #{matched}", self.class.name, execution_job_id, sout: 1 )
        matched
      end

      def generate_loop_execution_id(counter)
        "#{node.wf_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}_#{counter}"
      end

      def set_loop_execution_id(loop_execution_id)
        evaluate_on.instance_variable_set(:@current_loop_execution_id, loop_execution_id)
      end

      def log_action_performed(counter, loop_execution_id)
        base_context_manager.add_action_performed({
                                                    name: "loop_executed_#{counter}",
                                                    loop_execution_id: loop_execution_id,
                                                    loop_node: node.wf_node,
                                                    counter: counter
        })
      end

      def max_iteration
        user_max_iterations = (loop_data[:attempts] || self.class::MAX_ITERATION_COUNT).to_i
        [user_max_iterations, self.class::MAX_ITERATION_COUNT].min
      end

      def iterator_type
        :do_while
      end

      def schedule_next_iteration(result, evaluate_on)
        ::Utils::TaggedLogger.info("message = Scheduling Next Iteration | current_iteration = #{evaluate_on.instance_variable_get(:@current_iteration)} | total_iteration = #{evaluate_on.instance_variable_get(:@total_iteration)} | next_iteration = #{evaluate_on.instance_variable_get(:@next_iteration)} | result = #{result.inspect}", self.class.name, execution_job_id, sout: 1 )
        return throw(:break_iteration, result) unless result[:next_iteration] && !result[:should_break]
        wait_service = Workflow::Services::DelayHandler.new({
                                                              evaluate_on: evaluate_on,
                                                              workflow: workflow,
                                                              meta_data: {
                                                                node_type: :loop_block,
                                                                to_invoke: 'execute_loop_workflow_callback',
                                                                scheduled_time: enqueue_time,
                                                                enqueue_id: enqueue_id,
                                                              }
        })
        ::Utils::TaggedLogger.info("message = Enqueuing Next Iteration | enqueue_id = #{enqueue_id} | scheduled_time = #{enqueue_time}", self.class.name, execution_job_id, sout: 1 )
        wait_service.perform
        result[:should_break] = true
        throw :break_iteration, result
      end

      def enqueue_time
        loop_data[:interval].to_i.minutes.from_now.utc.iso8601
      end

      def enqueue_id
        return build_subflow_enqueue_id if Account.current.er_subflows? && evaluate_on.instance_variable_get(:@subflow_node_id).present?
        return build_loop_node_enqueue_id if Account.current.er_wf_loop_node? && evaluate_on.instance_variable_get(:@loop_node_id).present?
      end

      def build_subflow_enqueue_id
        "#{evaluate_on.id}_#{workflow.id}_#{evaluate_on.instance_variable_get(:@loop_node_id)}_#{evaluate_on.instance_variable_get(:@subflow_node_id)}_#{evaluate_on.instance_variable_get(:@current_iteration)}"
      end

      def build_loop_node_enqueue_id
        "#{evaluate_on.id}_#{workflow.id}_#{evaluate_on.instance_variable_get(:@loop_node_id)}_#{evaluate_on.instance_variable_get(:@current_iteration)}"
      end
    end
  end
end
