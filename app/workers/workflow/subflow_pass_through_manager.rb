# frozen_string_literal: true
module Workflow
  class SubflowPassThroughManager < BasePassThroughManager
    attr_reader :current_node, :execution_job_id, :sf_context_manager

    DATA_TYPES = SubflowDef::DATA_TYPES.invert

    PROJECTION_STRATEGY_MAP = {
      requesters: :requester_basic,
      agents: :agent_basic,
      service_items: :minimal,
      assets: :minimal
    }.freeze

    TASKABLE_EVALUATE_TYPE_MAP = {
      'Helpdesk::Ticket' => :ticket_fields,
      'Itil::Change' => :change_fields,
      'Itil::Release' => :release_fields,
      'Itil::Problem' => :problem_fields
    }.freeze

    def initialize(flow_root:, workflow:, evaluate_on:, doer: nil, execution_job_id: nil, current_node: nil, context_selector: :@workflow_meta)
      super(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on, doer: doer, execution_job_id: execution_job_id)
      @current_node = current_node
      @execution_job_id = execution_job_id
      @context_selector = context_selector
    end

    def execute
      raise_sf_node_id_required if evaluate_on.instance_variable_get(:@subflow_node_id).nil?

      log_infos('Starting')

      begin
        subflow_def = flow_root
        if current_node
          log_infos("Current node #{current_node}")
          # 'current_node' is provided only when invoked via WorkflowPassThroughService and determines if preprocessing is required
          collect_trigger_event_data
          subflow_def, node = get_subflow_def
          resolve_and_validate_inputs(subflow_def, node)
        end
        result = execute_subflow_service(subflow_def)

        process_outputs(result)
      rescue Workflow::Exceptions::Subflow::SubflowDataMismatch => e
        log_infos("Subflow data mismatch #{e.message}")
        evaluate_on.instance_variable_set(:@parent_trigger_event_context, nil)
        NewRelic::Agent.notice_error(e, { backtrace: e.backtrace })
        clear_subflow_context_file unless e.message[:args][:type].eql?(:input)
        cleanup_approval_meta if evaluate_on.approval_instance_check?
        raise e
      rescue => e
        log_execution_error(e)
        clear_subflow_context_file
        cleanup_trigger_event_data
        raise e
      end
    end

    protected

    # Processes FS objects by evaluating their conditions and populating data_hash
    def process_fs_object(input_or_output, data_hash, subflow_def, source)
      Rails.logger.info "[SUBFLOW_PASS_THROUGH_MANAGER] processing fs_object: #{input_or_output.inspect} for source: #{source.inspect} and data_hash: #{data_hash.inspect} for subflow_def: #{subflow_def.inspect}"
      key = input_or_output[:key]
      label = input_or_output[:label]
      value = input_or_output[:value].with_indifferent_access
      begin
        evaluator_data = evaluate_fs_object(value)
        validate_evaluator_data(evaluator_data, key, label, value, source, subflow_def)
        data_hash[key] = evaluator_data
      rescue => e
        raise_fs_object_mismatch_exception(
          key: label,
          source: source,
          expected: "#{value[:evaluate_type]}",
          actual: "#{e.message}",
          subflow_def: subflow_def
        )
      end
    end

    private

    def build_projection_strategy(evaluate_type)
      return :full if evaluate_type.nil?
      PROJECTION_STRATEGY_MAP[evaluate_type.to_sym] || :full
    end

    def evaluate_fs_object(value)
      filter_condition = build_filter_condition(value)
      sort_order = build_sort_order(value)
      projection_strategy = build_projection_strategy(value[:evaluate_type])
      log_evaluation_params(projection_strategy, filter_condition, sort_order, value)
      evaluate_type, evaluate_target = resolve_evaluate_type_and_target(value)
      return nil if evaluate_type.nil?
      orchestrator = create_orchestrator(evaluate_target)
      execute_orchestrator_evaluation(orchestrator, evaluate_type, filter_condition, sort_order, value, projection_strategy)
    end

    def log_evaluation_params(projection_strategy, filter_condition, sort_order, value)
      Rails.logger.info(
        "[SUBFLOW_PASS_THROUGH_MANAGER] projection_strategy: #{projection_strategy}, " \
        "filter_condition: #{filter_condition}, sort_order: #{sort_order} for value: #{value.inspect}"
      )
    end

    def resolve_evaluate_type_and_target(value)
      if task_parent_field_evaluation?(value)
        evaluate_type = TASKABLE_EVALUATE_TYPE_MAP[evaluate_on.taskable.class.name]
        [evaluate_type, evaluate_on.taskable]
      elsif task_tcpr_object_evaluation?(value)
        [value[:evaluate_type], evaluate_on.taskable]
      else
        [value[:evaluate_type], evaluate_on]
      end
    end

    def task_parent_field_evaluation?(value)
      evaluate_on.is_a?(Itil::ItTask) && value[:evaluate_type].present? && TASKABLE_EVALUATE_TYPE_MAP.value?(value[:evaluate_type].to_sym)
    end

    def task_tcpr_object_evaluation?(value)
      evaluate_on.is_a?(Itil::ItTask) && value[:evaluate_type].to_s != 'task_fields' && value[:parent_value].present? && TASKABLE_EVALUATE_TYPE_MAP.value?(value[:parent_value].to_sym)
    end

    def create_orchestrator(evaluate_target)
      Va::Evaluators::NodeEvaluatorOrchestrator.new(flow_root, workflow, evaluate_target, doer, execution_job_id, evaluate_on)
    end

    def execute_orchestrator_evaluation(orchestrator, evaluate_type, filter_condition, sort_order, value, projection_strategy)
      orchestrator.evaluate(
        evaluate_type,
        [filter_condition],
        sort_order,
        Array(value[:evaluate_on]).compact,
        projection_strategy
      )&.first
    end

    def build_filter_condition(value)
      value.except(:sort_by, :order_by, :evaluate_type).with_indifferent_access
    end

    def build_sort_order(value)
      return {} unless value[:sort_by].present? && value[:order_by].present?
      { sort_by: value[:sort_by], order_by: value[:order_by] }
    end

    def validate_evaluator_data(evaluator_data, key, label, value, source, subflow_def)
      Rails.logger.info "[SUBFLOW_PASS_THROUGH_MANAGER] evaluator_data: #{evaluator_data}"
      return unless evaluator_data.is_a?(Array)
      raise_fs_object_mismatch_exception(
        key: label,
        source: source,
        expected: "#{value[:evaluate_type]}",
        actual: 'Multiple results',
        subflow_def: subflow_def
      )
    end

    def resolve_and_validate_inputs(subflow_def, node)
      log_infos('resolve_and_validate_inputs')
      validate_key_mismatch(subflow_def, node.data[:mappings])
      resolvable_inputs = merge_mapping_with_data(subflow_def.input_data, node.data[:mappings])
      data = resolve_and_validate_data(resolvable_inputs, subflow_def, :input, @context_selector)
      data['node_label_id'] = 'input'
      log_infos("resolved_inputs: #{data}")
      evaluate_on.instance_variable_set(:@subflow_meta, { subflow_def.wf_node.to_s => data })
    ensure
      remove_instance_variable(:@render_hash) if instance_variable_defined?(:@render_hash)
    end

    def process_outputs(result)
      log_infos('Processing outputs')
      should_break, evaluate_on = result

      if should_break
        log_infos('Hidden Node encountered')
      else
        evaluate_on.instance_variable_set(:@parent_trigger_event_context, JSON.parse(BaseRedis.get_key(get_trigger_event_data_key)))
        should_break = evaluate_on.approval_instance_check?
        next_loop_iteration = !should_break && @evaluate_on.instance_variable_get(:@next_iteration) && Thread.current[:approval_node_resumption]
        should_break = true if next_loop_iteration
        resolve_and_validate_output(evaluate_on.approval_instance_check?, next_loop_iteration || Thread.current[:skip_next_iteration])
      end

      [should_break, evaluate_on]
    end

    def resolve_and_validate_output(approval_as_leaf_node = false, next_loop_iteration = false)
      log_infos("resolving and validating output, approval_as_leaf_node - #{approval_as_leaf_node}")
      data = resolve_output_placeholders
      log_infos("resolved_output: #{data}")
      save_output_to_parent(data) if data.present?
      evaluate_on.instance_variable_set(:@active_context_selector, :@subflow_meta)
      clear_subflow_context_file unless next_loop_iteration
      cleanup_trigger_event_data unless approval_as_leaf_node || next_loop_iteration
    ensure
      evaluate_on.remove_instance_variable(:@active_context_selector) if evaluate_on.instance_variable_defined?(:@active_context_selector)
    end

    def validate_invalid_fs_object_field_type(fs_object_item, subflow_def, source)
      Rails.logger.info "[SUBFLOW_PASS_THROUGH_MANAGER] validating invalid fs_object_field_type: #{fs_object_item.inspect} for subflow_def: #{subflow_def.inspect} and source: #{source.inspect}"
      expected_type = fs_object_item.dig(:fs_object, :name)
      nested_expected_type = fs_object_item.dig(:fs_object, :value)
      actual_type = fs_object_item.dig(:value, :evaluate_type)
      key = fs_object_item[:key]
      label = fs_object_item[:label]
      validate_fs_object_type_match(key, label, expected_type, actual_type, subflow_def, source, nested_expected_type)
      validate_custom_object_id_match(key, label, fs_object_item, subflow_def, source) if expected_type == 'custom_objects'
    end

    def validate_fs_object_type_match(key, label, expected_type, actual_type, subflow_def, source, nested_expected_type = nil)
      Rails.logger.info "[SUBFLOW_PASS_THROUGH_MANAGER] validating fs_object_type_match: #{key}, #{expected_type}, #{actual_type} for subflow_def: #{subflow_def.inspect} and source: #{source.inspect}"
      return if actual_type == expected_type
      expected_type = ((expected_type == 'custom_objects') ? Itil::BusinessObject.find_by(id: nested_expected_type)&.title : nested_expected_type) if nested_expected_type.present?
      raise_fs_object_mismatch_exception(
        key: label,
        source: source,
        expected: "#{expected_type.to_s}",
        actual: 'Invalid configuration',
        subflow_def: subflow_def
      )
    end

    def validate_custom_object_id_match(key, label, fs_object_item, subflow_def, source)
      Rails.logger.info "[SUBFLOW_PASS_THROUGH_MANAGER] validating custom_object_id_match: #{fs_object_item.inspect} for subflow_def: #{subflow_def.inspect} and source: #{source.inspect}"
      expected_custom_obj_id = fs_object_item.dig(:fs_object, :value)
      actual_custom_obj_id = fs_object_item.dig(:value, :evaluate_on)
      return if expected_custom_obj_id.to_s == actual_custom_obj_id.to_s
      expected_type = fs_object_item.dig(:fs_object, :name)
      actual_type = fs_object_item.dig(:value, :evaluate_type)
      raise_fs_object_mismatch_exception(
        key: label,
        source: source,
        expected: "#{expected_type} - #{expected_custom_obj_id}",
        actual: "#{actual_type} - #{actual_custom_obj_id}",
        subflow_def: subflow_def
      )
    end

    def raise_fs_object_mismatch_exception(key:, expected:, actual:, subflow_def:, source:)
      Rails.logger.info "[SUBFLOW_PASS_THROUGH_MANAGER] raising fs_object_mismatch_exception: #{key}, #{expected}, #{actual}, #{subflow_def}, #{source}"
      args = {
        type: source,
        key: key,
        expected: expected || 'Invalid configuration',
        result: actual
      }
      raise_data_mismatch_exception(args, subflow_def, source)
    end

    def fs_object?(item)
      item[:type] == DATA_TYPES.invert[:fs_object]
    end

    def cleanup_approval_meta
      log_infos('cleanup_approval_meta')
      meta_info = evaluate_on.is_a?(Itil::ItTask) ? evaluate_on.taskable.approval_meta_info : evaluate_on.approval_meta_info
      meta_info.delete(:linear_resumption)
      return unless evaluate_on.instance_variable_get(:@has_subflow_changes)

      subflow_execution_id = evaluate_on.instance_variable_get(:@current_subflow_execution_id)
      subflow_system_changes = evaluate_on.instance_variable_get(:@subflow_system_changes)
      subflow_system_changes[subflow_execution_id][:rule][:meta].delete(:approval_as_leaf)
    end

    def resolve_output_placeholders
      Rails.logger.info '[SUBFLOW_PASS_THROUGH_MANAGER] resolving output placeholders'
      trigger_event_context = evaluate_on.instance_variable_get(:@parent_trigger_event_context)
      raise Workflow::Exceptions::Subflow::ParentTriggerEventContextNotPresent.new("#{flow_root.id}") if trigger_event_context.nil?
      klass = trigger_event_context['flow_root_class'].constantize
      workflow_event = klass.find_by(id: trigger_event_context['event_id'])
      @subflow_node = workflow_event&.nodes&.find_by(wf_node: trigger_event_context['current_node'])

      subflow_def = get_subflow.subflow_defs.find_by(wf_node: Workflow::SubflowDef::TYPES[:subflow])
      return {} unless subflow_def.output_data.any? && @subflow_node
      resolve_and_validate_data(subflow_def.output_data, subflow_def, :output, :@subflow_meta)
    end

    def resolve_and_validate_data(resolvable_data, subflow_def, source, fetch_context)
      Rails.logger.info "[SUBFLOW_PASS_THROUGH_MANAGER] resolving and validating data: #{resolvable_data.inspect} for subflow_def: #{subflow_def.inspect} and source: #{source.inspect} and fetch_context: #{fetch_context.inspect}"
      return {} if resolvable_data.empty?

      evaluate_on.instance_variable_set(:@active_context_selector, fetch_context)
      data = {}

      resolvable_data.each do |item|
        item = item.with_indifferent_access
        if fs_object?(item)
          validate_invalid_fs_object_field_type(item, subflow_def, source)
          process_fs_object(item, data, subflow_def, source)
        else
          resolved_value = resolve_placeholders(evaluate_on, item[:value])
          expected_type = DATA_TYPES[item[:type]]
          parsed_value = parse_resolved_value(resolved_value, expected_type)
          unless value_matches_type?(parsed_value, expected_type)
            raise_data_mismatch_exception(
              build_mismatch_args(item[:label], expected_type, parsed_value, source),
              subflow_def,
              source
            )
          end
          parsed_value = parsed_value.to_json if expected_type.eql?(:object)
          data[item[:key]] = parsed_value
        end
      end

      data
    ensure
      evaluate_on.remove_instance_variable(:@active_context_selector) if evaluate_on.instance_variable_defined?(:@active_context_selector)
    end

    def build_mismatch_args(key, expected_type, resolved_value, source)
      log_infos("#{source} data mismatch: #{key}, #{expected_type}, resolved_value: #{resolved_value}...")
      {
        type: source,
        expected: expected_type.to_s.capitalize,
        result: resolved_value.class.to_s.capitalize,
        key: key
      }
    end

    def parse_resolved_value(value, expected_type)
      Workflow::Resolvers::DataTypeResolver.new(value, expected_type).resolve
    end

    def value_matches_type?(value, expected_type)

      case expected_type
      when :string
        value.is_a?(String)
      when :number
        value.is_a?(Integer)
      when :boolean
        value.is_a?(TrueClass) || value.is_a?(FalseClass)
      when :array
        value.is_a?(Array)
      when :object
        value.is_a?(Hash)
      else
        false
      end
    end

    def raise_data_mismatch_exception(args, subflow_def, source)
      if source.eql?(:output)
        if evaluate_on.instance_variable_get(:@has_subflow_changes)
          construct_activities_for_output(args)
        else
          construct_activities_for_input(args, (current_node ? subflow_def : flow_root))
        end
      else
        construct_activities_for_input(args, subflow_def)
      end
      evaluate_on.instance_variable_set('@wf_action_executed', true)
      raise Workflow::Exceptions::Subflow::SubflowDataMismatch.new({ args: args, evaluate_on: evaluate_on })
    end

    def construct_activities_for_input(args, trigger)
      context_manager = Workflow::ContextManagers::SubflowContextManager.new(
        flow_root: trigger,
        workflow: trigger.workflow,
        evaluate_on: evaluate_on,
        execution_job_id: execution_job_id
      )
      context_manager.add_action_performed({ name: :subflow_data_mismatch, value: args })
      context_manager.send(:collect_action_changes)
    end

    def construct_activities_for_output(args)
      subflow_execution_id = evaluate_on.instance_variable_get(:@current_subflow_execution_id)
      system_changes = evaluate_on.instance_variable_get(:@subflow_system_changes)
      system_changes[subflow_execution_id][:rule][:changes][:subflow_data_mismatch] = { args: args }
    end

    def get_subflow_def
      node = flow_root.nodes.find_by(wf_node: current_node.to_i)
      @subflow = node.node_mapping.workflow
      [@subflow.subflow_defs.find_by(wf_node: Workflow::SubflowDef::TYPES[:subflow]), node]
    end

    def validate_key_mismatch(subflow_def, node_data)
      node_data_by_key = node_data.index_by { |item| item[:key] }

      subflow_def.input_data.each do |mapping|
        key = mapping[:key]
        next if node_data_by_key[key].present?

        args = {
          type: :input,
          expected: DATA_TYPES[mapping[:type]].to_s.capitalize,
          result: 'Invalid configuration',
          key: mapping[:label]
        }
        raise_data_mismatch_exception(args, subflow_def, :input)
      end
    end

    def merge_mapping_with_data(mappings, data)
      # Combine values from mappings with their corresponding data types from data.
      data_by_key = data.index_by { |item| item[:key] }
      mappings.each do |mapping|
        key = mapping[:key]
        value = data_by_key[key]&.dig(:value)
        mapping[:value] = value
      end
      mappings
    end

    def save_output_to_parent(resolved_output)
      log_infos('saving output to parent')
      parent_event_context = evaluate_on.instance_variable_get(:@parent_trigger_event_context)
      parent_obj = parent_event_context['flow_root_class'].constantize.find_by(id: parent_event_context['event_id'])
      if parent_obj.is_a?(Workflow::SubflowDef) && [11002, 11003].include?(parent_obj.wf_node) # todo move this to model.
        file_name = Workflow::FunctionalDataUtil::CONTEXT_LOOP_DATA_FILE_NAME % {
          evaluate_on_id: evaluate_on.id,
          loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
          job_id: execution_job_id,
          iteration: evaluate_on.instance_variable_get(:@current_iteration)
        }
        data = get_parent_loop_block_data(file_name)
        @context_selector = :@loop_block_meta
      else
        file_name = Workflow::FunctionalDataUtil::CONTEXT_DATA_FILE_NAME % { job_id: execution_job_id }
        data = get_parent_workflow_data(file_name)
      end
      data ||= {}
      current_subflow_node = evaluate_on.instance_variable_get(:@parent_trigger_event_context)['current_node']
      resolved_output['node_label_id'] = node_label_id(@subflow_node.data[:label_id], :subflow)
      data[current_subflow_node.to_s] = resolved_output
      log_infos("saved_output: #{data}")
      update_parent_workflow_data(file_name, data)
    end

    def get_parent_workflow_data(file_name)
      return evaluate_on.instance_variable_get(:@workflow_meta) if current_node

      begin
        Marshal.load(CloudAdapter::Storage.read(file_name, S3_CONFIG[:bucket]))
      rescue Aws::S3::Errors::NoSuchKey => ex
        NewRelic::Agent.notice_error(ex)
        Rails.logger.info("read_context_data_NoSuchKey #{file_name} error: #{ex.inspect}")
        {}
      end
    end

    def get_parent_loop_block_data(file_name)
      return evaluate_on.instance_variable_get(:@loop_block_meta) if current_node

      begin
        Marshal.load(CloudAdapter::Storage.read(file_name, S3_CONFIG[:bucket]))
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.info("Error While read S3 File:: #{file_name} on get_parent_loop_block_data, error: #{e.inspect}")
        {}
      end
    end

    def update_parent_workflow_data(file_name, data)
      if current_node
        existing_context = evaluate_on.instance_variable_get(@context_selector) || {}
        updated_context = existing_context.merge(data)
        evaluate_on.instance_variable_set(@context_selector, updated_context)
      else
        CloudAdapter::Storage.store(file_name, Marshal.dump(data), S3_CONFIG[:bucket])
      end
    end

    def clear_subflow_context_file
      begin
        clear_context_data(evaluate_on, get_subflow.id)
      rescue Workflow::Exceptions::Common::JidException => _e
        log_infos('jid not present in subflow context clear')
        NewRelic::Agent.notice_error(Workflow::Exceptions::Common::JidException.new('jid not present in subflow context clear'))
      end
    end

    def get_subflow
      # If current_node exists, manager is invoked from workflow_pass_through with parent_workflow; otherwise, use workflow.
      current_node ? @subflow : workflow
    end

    def execute_subflow_service(subflow_def)
      service = Workflow::SubflowPassThroughService.new(
        flow_root: subflow_def,
        workflow: subflow_def.workflow,
        evaluate_on: evaluate_on,
        doer: doer,
        execution_job_id: execution_job_id
      )
      @sf_context_manager = service.context_manager
      service.execute
    end

    def raise_sf_node_id_required
      log_infos('Subflow node ID not present on init')
      raise Workflow::Exceptions::Subflow::SubflowNodeIdNotFound.new("workflow: #{workflow.id}, evaluate_on: #{evaluate_on.id}, jid: #{Current.wf_jid}, source: 'SUBFLOW_PASS_THROUGH_MANAGER'")
    end
  end
end
