# frozen_string_literal: true

module Workflow
  module IterationStrategies
    # == Workflow::IterationStrategies::ForEach
    #
    # Implements a for-each loop strategy over a collection.
    # Inherits shared logic from Workflow::IterationStrategies::Base.

    class ForEach < Base
      def initialize(flow_root:, workflow:, evaluate_on:, doer: nil, execution_job_id: nil, subflow_def:, node: nil, context_manager: nil, base_context_manager: nil, collection: [])
        super(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on, doer: doer, execution_job_id: execution_job_id, subflow_def: subflow_def, node: node, context_manager: context_manager, base_context_manager: base_context_manager, collection: collection)
      end

      def execute
        result = nil
        count = [self.class::MAX_ITERATION_COUNT, collection.keys.count].min
        start = start_from || 0
        set_iteration_vars(count, start)
        ::Utils::TaggedLogger.info("message = Iteration Invoked | start_index = #{start} | executable_count = #{count} | collection_count = #{collection.keys.count}", self.class.name, execution_job_id, sout: 1 )
        result = catch(:break_iteration) do
          iterate_over_collection(collection, count, start) { |counter, item| result = yield_iteration(counter, item) }
          result # Ensure the last value of result is returned if throw is not called
        end
        result
      rescue => e
        ::Utils::TaggedLogger.info("Fatal error in ForEach#execute: #{e.message}", self.class.name, execution_job_id, sout: 1)
        raise
      end

      private

      def set_iteration_vars(total, current)
        evaluate_on.instance_variable_set(:@total_iteration, total.to_i)
        evaluate_on.instance_variable_set(:@current_iteration, current.to_i)
        next_iteration = current.to_i < (total.to_i - 1)
        evaluate_on.instance_variable_set(:@next_iteration, next_iteration)
        ::Utils::TaggedLogger.info("message = Iteration Vars Set | total_iteration = #{total} | current_iteration = #{current} | next_iteration = #{next_iteration}", self.class.name, execution_job_id, sout: 1 )
      end

      def update_current_iteration(current)
        evaluate_on.instance_variable_set(:@current_iteration, current.to_i)
      end

      def start_from
        evaluate_on.instance_variable_get(:@current_iteration).to_i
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

      def should_continue?(result)
        !result[:should_break]
      end

      def iterate_over_collection(collection, count, start)
        collection.take(count).to_h.each do |counter, item|
          next if counter.to_i < start
          yield(counter.to_i, item)
        end
      end

      def yield_iteration(counter, item)
        Rails.logger.info("loop_block_meta:: #{evaluate_on.instance_variable_get(:@loop_block_meta)}")
        context_manager.clean_up_instances
        update_current_iteration(counter)
        context_manager.load_loop_context
        loop_execution_id = generate_loop_execution_id(counter)
        set_loop_execution_id(loop_execution_id)
        log_action_performed(counter, loop_execution_id)
        ::Utils::TaggedLogger.info("message = Iteration Started | counter = #{counter} | data = #{item.inspect}", self.class.name, execution_job_id, sout: 1 )
        result = execute_loop_service
        base_context_manager.remove_action_performed unless context_manager.actions_performed.present? || context_manager.assoc_actions_performed.present?
        evaluate_next_iteration(result)
        ::Utils::TaggedLogger.info("message = Iteration Completed | counter = #{counter} | result = #{result.inspect}", self.class.name, execution_job_id, sout: 1 )
        break_iteration_unless_continue(result, counter)
        result
      rescue StandardError => e
        ::Utils::TaggedLogger.info("Error at iteration #{counter}: #{e.message}", self.class.name, execution_job_id, sout: 1)
        raise e
      end

      def break_iteration_unless_continue(result, counter)
        throw :break_iteration, result unless should_continue?(result)
        ::Utils::TaggedLogger.info("message = Proceeding to next iteration | counter = #{counter + 1}", self.class.name, execution_job_id, sout: 1 )
      end

      def iterator_type
        :for_each
      end
    end
  end
end
