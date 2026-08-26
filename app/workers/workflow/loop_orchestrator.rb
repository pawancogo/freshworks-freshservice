# frozen_string_literal: true

module Workflow
  # == Workflow::LoopOrchestrator
  #
  # Orchestrates workflow node/subflow execution, and delegates to a collection-based
  # iteration strategy (see Workflow::IterationStrategies) when required.
  #
  # === Purpose
  # Handles workflow node traversal, subflow management, and delegates to the correct
  # iteration strategy (for-each, do-while, etc.) for collection-based loops.
  #
  # === Usage
  #   orchestrator = Workflow::LoopOrchestrator.new(
  #     flow_root: flow_root,
  #     workflow: workflow,
  #     evaluate_on: evaluate_on,
  #     doer: doer,
  #     execution_job_id: execution_job_id,
  #     current_node: current_node
  #   )
  #   result = orchestrator.execute
  #
  # === Integration
  #   - Delegates to Workflow::IterationStrategies via Factory, inferring strategy type from subflow_def.wf_node.
  class LoopOrchestrator < SubflowPassThroughManager
    attr_reader :current_node, :execution_job_id, :flow_root, :base_context_manager

    def initialize(flow_root:, workflow:, evaluate_on:, doer: nil, execution_job_id: nil, current_node: nil, base_context_manager: nil)
      super(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on, doer: doer, execution_job_id: execution_job_id)
      @flow_root = flow_root
      @current_node = current_node
      @execution_job_id = execution_job_id
      @base_context_manager = base_context_manager
    end

    # Main execution entry point.
    # Delegates to the appropriate iteration strategy.
    def execute
      ::Utils::TaggedLogger.info('message = LoopOrchestrator execution started', self.class.name, execution_job_id, sout: 1)
      subflow_def, flow_root_obj, node_obj = resolve_subflow_and_node
      strategy_type = infer_strategy_type(subflow_def)
      if strategy_type
        ::Utils::TaggedLogger.info("message = Executing strategy | strategy_type = #{strategy_type}", self.class.name, execution_job_id, sout: 1)
        result = execute_strategy(strategy_type, flow_root_obj, subflow_def, node_obj)
        ::Utils::TaggedLogger.info("message = Strategy execution result | result = #{result.inspect}", self.class.name, execution_job_id, sout: 1)
        result
      else
        ::Utils::TaggedLogger.info('message = Default result returned - No Strategy', self.class.name, execution_job_id, sout: 1)
        process_result(default_result)
      end
    end

    private

    def resolve_subflow_and_node
      if current_node
        collect_parent_trigger_event
        collect_trigger_event_data
        subflow_def, node_obj = fetch_subflow_def_by_wf_node
        [subflow_def, subflow_def, node_obj]
      else
        subflow_def, node_obj = fetch_subflow_def_by_mapping
        [subflow_def, @flow_root, node_obj]
      end
    end

    def infer_strategy_type(subflow_def)
      node_type = subflow_def.wf_node
      case node_type
      when Workflow::SubflowDef::TYPES[:for_loop]
        :for_each
      when Workflow::SubflowDef::TYPES[:do_while_loop]
        :do_while
      else
        raise Workflow::Exceptions::Loop::InvalidStrategyError.new("Invalid strategy type: #{node_type}")
      end
    end

    def execute_strategy(strategy_type, flow_root_obj, subflow_def, node_obj)
      strategy_class = Workflow::Factories::IterationStrategyFactory.get_executor(strategy_type)
      context_manager = Workflow::ContextManagers::LoopContextManager.new(flow_root: flow_root_obj, workflow: flow_root_obj.workflow, evaluate_on: evaluate_on, execution_job_id: execution_job_id)
      context_manager.load_loop_context
      strategy = strategy_class.new(
        flow_root: flow_root_obj,
        workflow: flow_root_obj.workflow,
        evaluate_on: evaluate_on,
        doer: doer,
        execution_job_id: execution_job_id,
        subflow_def: subflow_def,
        node: node_obj,
        context_manager: context_manager,
        base_context_manager: base_context_manager,
        collection: strategy_type.eql?(:for_each) ? retrieve_collection(subflow_def, node_obj, context_manager) : []
      )
      result = strategy.execute
      process_result(result)
      result
    rescue Workflow::Exceptions::Loop::InvalidCollectionError => e
      node = flow_root.nodes.find_by(wf_node: current_node)
      ::Utils::TaggedLogger.info("COLLECTION_INVALID for node #{node.wf_node} (#{node.label}) => #{e.message}", self.class.name, execution_job_id, sout: 1)
      base_context_manager.add_action_performed({ name: :loop_invalid_collection, value: node.label })
      raise e
    end

    def retrieve_collection(subflow_def, node_obj, context_manager)
      collection = retrieve_collection_object(node_obj)
      Rails.logger.info "Collect_At_orchestrator #{collection}"
      return collection.except('node_label_id') if collection.present?
      collection_data = fetch_and_validate_collection(subflow_def)
      convert_and_store_object(subflow_def, collection_data, node_obj, context_manager)
    end

    def retrieve_collection_object(node_obj)
      workflow_meta = evaluate_on.instance_variable_get(:@workflow_meta) || {}
      loop_block_meta = evaluate_on.instance_variable_get(:@loop_block_meta) || {}
      wf_node_str = node_obj.wf_node.to_s
      if workflow_meta.key?(wf_node_str)
        workflow_meta[wf_node_str]
      elsif loop_block_meta.key?(wf_node_str)
        loop_block_meta[wf_node_str]
      else
        []
      end
    end

    def convert_and_store_object(subflow_def, collection, node_obj, context_manager)
      loop_data = subflow_def.loop_data.with_indifferent_access
      normalized = normalize_collection(collection, loop_data[:parent_type])
      object_data = normalized.map do |idx, item|
        context_obj = Workflow::Service::IterationContextBase.build(
          parent_type: loop_data[:parent_type],
          name: loop_data[:name],
          evaluate_on: loop_data[:evaluate_on],
          **item
        )
        [idx, context_obj]
      end.to_h
      store_node_context(evaluate_on, :loop_block, node_obj.data[:label_id], node_obj.wf_node.to_s, object_data.dup)
      store_context_data(evaluate_on, workflow.id)
      object_data
    end

    private

    def normalize_collection(collection, parent_type)
      if collection.is_a?(Array)
        if collection.all? { |item| item.is_a?(Hash) }
          result = {}
          idx = 0
          while idx < collection.length
            item = collection[idx]
            result[idx.to_s] = (parent_type == 'parser') ? { 'value' => item } : item
            idx += 1
          end
          result
        else
          result = {}
          idx = 0
          while idx < collection.length
            item = collection[idx]
            result[idx.to_s] = { 'value' => item }
            idx += 1
          end
          result
        end
      elsif collection.is_a?(Hash)
        result = {}
        keys = collection.keys
        idx = 0
        while idx < keys.length
          k = keys[idx]
          v = collection[k]
          result[idx.to_s] = { k => v }
          idx += 1
        end
        result
      else
        raise Workflow::Exceptions::Loop::InvalidCollectionError, "Unsupported collection type: #{collection.class}"
      end
    end

    def fetch_and_validate_collection(subflow_def)
      resolver = Workflow::Services::CollectionFetcherService.new(
        evaluate_on: evaluate_on,
        subflow_def: subflow_def,
        execution_job_id: execution_job_id,
        doer: doer
      )
      collection = resolver.resolve
      validate_collection!(collection)
      collection
    end

    # Validates that the collection is an Array.
    def validate_collection!(collection)
      raise Workflow::Exceptions::Loop::InvalidCollectionError.new("collection must be an Array, collection:: #{collection.inspect}") if collection.blank?
    end

    def process_result(result)
      return if result[:should_break]
      evaluate_on.instance_variable_set(:@parent_trigger_event_context, JSON.parse(BaseRedis.get_key(get_trigger_event_data_key)))
      clear_loop_context_file
    end

    def default_result
      { should_break: false, evaluate_on: evaluate_on, next_iteration: false }
    end

    # Returns [subflow_def, node_obj]
    def fetch_subflow_def_by_mapping
      loop_node_id = evaluate_on.instance_variable_get(:@loop_node_id)
      node_obj = Workflow::WorkflowNode.find_by(id: loop_node_id, account_id: Account.current.id)
      mapping = Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, wf_node_id: loop_node_id)
      @subflow = mapping.workflow
      [@subflow.subflow_defs.first, node_obj]
    end

    # Returns [subflow_def, node_obj]
    def fetch_subflow_def_by_wf_node
      node_obj = flow_root.nodes.find_by(wf_node: current_node.to_i, account_id: Account.current.id)
      @subflow = node_obj.node_mapping.workflow
      [@subflow.subflow_defs.first, node_obj]
    end

    def get_trigger_event_data_key
      Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
        execution_job_id: execution_job_id,
        evaluate_on_id: evaluate_on.id,
        loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
        current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
      }
    end

    def collect_parent_trigger_event
      trigger_parent_event_data = {
        event_id: flow_root.id,
        current_node: current_node.to_i,
        flow_root_class: flow_root.class.name
      }

      event_key = Itil::RedisKeys::LOOP_PARENT_TRIGGER_EVENT % {
        execution_job_id: execution_job_id,
        evaluate_on_id: evaluate_on.id,
        loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id)
      }
      BaseRedis.set_key(event_key, trigger_parent_event_data.to_json)
    end

    def get_subflow
      current_node ? @subflow : workflow
    end

    def clear_loop_context_file
      begin
        workflow = get_subflow
        fetch_context = :@workflow_meta
        fetch_context = :@loop_block_meta if workflow.loop_block?
        evaluate_on.instance_variable_set(:@active_context_selector, fetch_context)
        clear_context_data(evaluate_on, get_subflow.id)
      rescue Workflow::Exceptions::Common::JidException => _e
        Rails.logger.info '[LoopOrchestrator] jid not present to clear loop context'
        NewRelic::Agent.notice_error(Workflow::Exceptions::Common::JidException.new('jid not present to clear loop context'))
      ensure
        evaluate_on.remove_instance_variable(:@active_context_selector) if evaluate_on.instance_variable_defined?(:@active_context_selector)
      end
    end
  end
end
