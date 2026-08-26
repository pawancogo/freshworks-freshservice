# frozen_string_literal: true

module Workflow
  module IterationStrategies
    # == Workflow::IterationStrategies::Base
    #
    # Abstract base class for all iteration strategies (e.g., for-each, do-while).
    #
    # === Purpose
    # Provides shared logic for iterating over a collection (for-each) or based on a condition (do-while),
    # setting up per-iteration context, and delegating loop control to subclasses via the `should_continue?` method.
    #
    # === Usage
    #   - For-each: Accepts a collection (Array) to iterate over.
    #     - For each iteration, sets `current_iteration` (index) and `current_item` (element).
    #     - Subclasses should call `execute_for_each`.
    #   - Do-while: Executes at least once, continues while `should_continue?` returns true and max iterations not reached.
    #     - Subclasses should call `execute_do_while`.
    #   - Both methods execute up to MAX_ITERATION_COUNT.
    #   - `current_item` is available for use in each iteration (e.g., in services or evaluation).
    #   - Does not pass current_item to services by default; use the instance variable if needed.
    #
    # === Example (For-Each)
    #   orchestrator = Workflow::IterationStrategies::ForEach.new(
    #     flow_root: flow_root,
    #     workflow: workflow,
    #     evaluate_on: evaluate_on,
    #     doer: doer,
    #     execution_job_id: execution_job_id,
    #   )
    #   should_break, updated_evaluate_on = orchestrator.execute
    #
    # === Example (Do-While)
    #   orchestrator = Workflow::IterationStrategies::DoWhile.new(
    #     flow_root: flow_root,
    #     workflow: workflow,
    #     evaluate_on: evaluate_on,
    #     doer: doer,
    #     execution_job_id: execution_job_id
    #   )
    #   should_break, updated_evaluate_on = orchestrator.execute
    #
    # === Extension Points
    #   - Override `should_continue?` in subclasses to implement custom loop logic.
    #
    # === Integration
    #   - Use with Workflow::Factories::IterationStrategyFactory to select orchestrator type.
    #   - Designed to be used by higher-level workflow orchestrators or directly.
    class Base
      include Workflow::FunctionalDataUtil
      MAX_ITERATION_COUNT = Rails.env.development? ? 3 : 50

      attr_reader :flow_root, :workflow, :evaluate_on, :doer, :execution_job_id, :current_iteration, :subflow_def, :node, :current_item, :context_manager, :base_context_manager, :collection

      def initialize(flow_root:, workflow:, evaluate_on:, doer: nil, execution_job_id: nil, subflow_def:, node: nil, context_manager: nil, base_context_manager: nil, collection: [])
        @flow_root = flow_root
        @workflow = workflow
        @evaluate_on = evaluate_on
        @doer = doer
        @execution_job_id = execution_job_id
        @subflow_def = subflow_def
        @current_iteration = nil
        @current_item = nil
        @node = node
        @context_manager = context_manager
        @base_context_manager = base_context_manager
        @collection = collection
      end

      # Subclasses must implement this to provide their loop logic.
      def execute
        raise NotImplementedError, 'Subclasses must implement execute'
      end

      protected

      # Subclasses override this to control loop logic
      def should_continue?(should_break)
        raise NotImplementedError, 'Subclasses must implement should_continue?'
      end

      def iterator_type
        raise NotImplementedError, 'Subclasses must implement iterator_type'
      end

      # Calls the loop pass-through service for workflow execution.
      # Uses instance variables for context; does not pass current_item directly.
      def execute_loop_service
        Workflow::LoopPassThroughService.new(
          flow_root: flow_root,
          workflow: flow_root.workflow,
          evaluate_on: evaluate_on,
          doer: doer,
          execution_job_id: execution_job_id,
          context_manager: context_manager,
          iterator_type: iterator_type
        ).execute
      end

      def evaluate_next_iteration(result)
        if result[:should_break]
          log_hidden_event(result)
        elsif !result[:should_break] && !result[:next_iteration]
          update_parent_context_from_redis
        elsif !result[:should_break] && result[:next_iteration]
          handle_next_iteration_event_key
        end
        result
      end

      private

      def log_hidden_event(result)
        ::Utils::TaggedLogger.info("message = Hidden Event Encountered | result = #{result.inspect}", self.class.name, execution_job_id, sout: 1 )
      end

      def update_parent_context_from_redis
        parent_context = JSON.parse(BaseRedis.get_key(get_trigger_event_data_key))
        evaluate_on.instance_variable_set(:@parent_trigger_event_context, parent_context)
      end

      def handle_next_iteration_event_key
        event_key = Itil::RedisKeys::LOOP_PARENT_TRIGGER_EVENT % {
          execution_job_id: execution_job_id,
          evaluate_on_id: evaluate_on.id,
          loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id)
        }
        parent_event_data = BaseRedis.get_key(event_key)
        parsed_parent_data = JSON.parse(parent_event_data)
        updated_counter = evaluate_on.instance_variable_get(:@current_iteration).to_i + 1
        parent_context = BaseRedis.get_key(get_trigger_event_data_key(counter: updated_counter))

        if parent_context.nil?
          key = get_trigger_event_data_key(counter: updated_counter)
          parsed_parent_data['counter'] = updated_counter
          BaseRedis.set_key(key, parsed_parent_data.to_json)
        end
        clear_loop_context_file
      end

      def node_label_id(label_id, type)
        "#{Workflow::FunctionalNodesUtil::NODE_PREFIX[type]}#{label_id}"
      end

      def get_trigger_event_data_key(counter: evaluate_on.instance_variable_get(:@current_iteration).to_i)
        Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
          execution_job_id: execution_job_id,
          evaluate_on_id: evaluate_on.id,
          loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
          current_iteration: counter
        }
      end

      def clear_loop_context_file
        begin
          loop_node_id = evaluate_on.instance_variable_get(:@loop_node_id).to_i
          wf_id = Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, wf_node_id: loop_node_id).subflow_id
          evaluate_on.instance_variable_set(:@active_context_selector, :@loop_block_meta)
          clear_context_data(evaluate_on, wf_id)
        rescue Workflow::Exceptions::Common::JidException => _e
          Rails.logger.info '[LoopOrchestrator] jid not present to clear loop context'
          NewRelic::Agent.notice_error(Workflow::Exceptions::Common::JidException.new('jid not present to clear loop context'))
        ensure
          evaluate_on.remove_instance_variable(:@active_context_selector) if evaluate_on.instance_variable_defined?(:@active_context_selector)
        end
      end
    end
  end
end
