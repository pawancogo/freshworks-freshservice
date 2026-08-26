# frozen_string_literal: true

require_relative 'node_id_generator'
require_relative 'additional_config_builder'
require_relative 'node_hash_builder'
require_relative 'action_library'
require 'yaml'

module AutomatedWorkflowFramework
  class WorkflowConfigurationBuilder
    CHAR_TO_TYPE = {
      'E' => :event,
      'C' => :condition,
      'A' => :action,
      'W' => :webrequest,
      'O' => :orchestration,
      'R' => :reader,
      'X' => :expression,
      'T' => :timer,
      'P' => :parser
    }.freeze
    ALLOWED_NODE_TYPES = [:webrequest, :orchestration, :timer].freeze

    def initialize(default_status: 2)
      @node_id_generator = NodeIdGenerator.new
      @additional_config_builder = AdditionalConfigBuilder.new
      @node_hash_builder = NodeHashBuilder.new
      @default_status = default_status

      @node_registries = load_node_registries_once
      @action_library = ActionLibrary.instance.tap(&:load!)
    end

    def build_workflow_config(scenario_data)
      reset_builders

      # Check if using declarative flow structure
      return build_workflow_from_declarative_flow(scenario_data) if scenario_data[:flow_structure] || scenario_data['flow_structure']

      path = scenario_data[:path] || scenario_data['path']
      node_keys = scenario_data[:nodes] || scenario_data['nodes']

      raise 'Path required for workflow building' unless path
      raise 'Nodes required for workflow building' unless node_keys
      raise "Path length (#{path.length}) must match nodes length (#{node_keys.length})" if path.length != node_keys.length

      event_partitions = partition_path_into_events(path, node_keys)
      build_workflow(scenario_data, event_partitions)
    end

    # ===== DECLARATIVE FLOW BUILDER =====
    def build_workflow_from_declarative_flow(scenario_data)
      flow_structure = scenario_data[:flow_structure] || scenario_data['flow_structure']
      raise 'Flow structure required' unless flow_structure

      # Step 1: Parse flow structure and create node registry
      node_registry = {}

      flow_structure.each do |node_key, node_config|
        node_key_str = node_key.to_s
        node_def = find_node_in_registries(node_key_str)

        if node_def.nil?
          Rails.logger.warn "Node definition not found for: #{node_key_str}"
          next
        end

        node_type = node_def[:type].to_sym
        node_id = @node_id_generator.generate_id(node_type)

        node_registry[node_key_str] = {
          id: node_id,
          friendly_id: node_key_str,
          type: node_type,
          label: node_def[:label] || node_key_str.humanize,
          data: node_def,
          config: normalize_config(node_config)
        }
      end

      # Step 2: Build events based on flow structure
      event_partitions = []
      current_event = nil
      current_event_nodes = []
      processed_nodes = Set.new

      # Start with first node (should be an event trigger)
      first_node_key = flow_structure.keys.first.to_s
      queue = [first_node_key]

      while queue.any?
        node_key = queue.shift
        next if processed_nodes.include?(node_key)

        node_info = node_registry[node_key]
        unless node_info
          Rails.logger.warn "Node info not found in registry for: #{node_key}"
          next
        end

        processed_nodes << node_key
        node_type = node_info[:type]
        node_config = node_info[:config]

        Rails.logger.info "Processing node: #{node_key} (type: #{node_type})"

        # Create new event for event triggers
        if node_type == :event
          # Close previous event if exists
          if current_event && current_event_nodes.any?
            event_partitions << { event: current_event, nodes: current_event_nodes }
            current_event_nodes = []
          end

          current_event = {
            id: node_info[:id],
            friendly_id: node_key,
            type: :event,
            label: node_info[:label],
            data: node_info[:data][:data] || {},
            is_hidden: node_info[:data][:is_hidden] || false,
            additional_config: node_info[:data][:additional_config] || {}
          }

          # Queue next node from event
          next_key = node_config[:next]
          queue << next_key.to_s if next_key && next_key.to_s != 'null'

        elsif ALLOWED_NODE_TYPES.include?(node_type)
          # Add to current event
          current_event_nodes << node_info

          # Check if we need to create hidden event
          next_key = node_config[:next]
          if next_key && next_key.to_s != 'null'
            # Close current event
            if current_event
              event_partitions << { event: current_event, nodes: current_event_nodes }
              current_event_nodes = []
            end

            # Create hidden event
            hidden_event_id = @node_id_generator.generate_id(:event)
            hidden_event_label = 'Response'
            hidden_event_type = case node_type
                                when :webrequest
                                  3
                                when :timer
                                  4
                                when :orchestration
                                  2
                                else
                                  1
            end

            current_event = {
              id: hidden_event_id,
              friendly_id: "#{node_key}_hidden_event",
              type: :event,
              label: hidden_event_label,
              data: { events: [], performer: { type: 3 } },
              is_hidden: true,
              additional_config: { visible: 0, type: hidden_event_type }
            }

            # Queue next node
            queue << next_key.to_s
          end

        else
          # Regular node (condition, action, reader, etc.)
          current_event_nodes << node_info

          if node_type == :condition
            # Queue both branches
            on_true = node_config[:on_true]
            on_false = node_config[:on_false]

            queue << on_true.to_s if on_true && on_true.to_s != 'null'
            queue << on_false.to_s if on_false && on_false.to_s != 'null'
          else
            # Queue next node
            next_key = node_config[:next]
            queue << next_key.to_s if next_key && next_key.to_s != 'null'
          end
        end
      end
      event_partitions << { event: current_event, nodes: current_event_nodes } if current_event

      Rails.logger.info "Event partitions: #{event_partitions.size}"
      build_workflow_with_declarative_flow(scenario_data, event_partitions, node_registry, flow_structure)
    end

    def normalize_config(config)
      return {} unless config

      normalized = {}
      config.each do |key, value|
        normalized[key.to_sym] = value
      end
      normalized
    end

    def build_workflow_with_declarative_flow(scenario_data, event_partitions, node_registry, flow_structure)
      all_event_ids = event_partitions.map { |ep| ep[:event][:id] }
      all_node_ids = event_partitions.flat_map { |ep| ep[:nodes].map { |n| n[:id] } }
      additional_config = @additional_config_builder.build_simple_config(all_event_ids.first, all_node_ids)

      event_configs = event_partitions.map do |event_partition|
        event = event_partition[:event]
        nodes = event_partition[:nodes]

        # Build custom flow based on declarative structure
        flow_config = build_declarative_flow(event, nodes, node_registry, flow_structure)
        event_additional_config = event[:additional_config]
        node_configs = nodes.map { |node| @node_hash_builder.build_node_hash(node[:data], node[:id]) }

        {
          wf_node: event[:id],
          data: event[:data] || build_event_data(nil),
          flow: flow_config,
          label: event[:label] || event[:friendly_id].to_s.humanize,
          additional_config: event_additional_config,
          nodes: node_configs
        }
      end

      {
        name: scenario_data[:name] || 'Workflow',
        description: scenario_data[:description] || '',
        status: @default_status,
        position: 1,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        additional_config: additional_config,
        events: event_configs
      }
    end

    def build_declarative_flow(event, nodes, node_registry, flow_structure)
      return {} if nodes.empty?

      flow = {}

      # Event to first node
      if event[:is_hidden] && event[:additional_config][:type].to_i == 0
        flow[event[:id]] = { 1 => nodes.first[:id] }
      else
        flow[event[:id]] = nodes.first[:id]
      end

      # Build flow for each node based on declarative structure
      nodes.each do |node|
        node[:friendly_id]
        node_config = node[:config]

        next unless node_config

        if node[:type] == :condition
          # Condition branches
          on_true_key = node_config[:on_true]
          on_false_key = node_config[:on_false]

          condition_flow = {}

          if on_true_key && on_true_key.to_s != 'null'
            target_node = find_node_in_current_event(on_true_key.to_s, nodes)
            condition_flow[1] = target_node[:id] if target_node
          end

          if on_false_key && on_false_key.to_s != 'null'
            target_node = find_node_in_current_event(on_false_key.to_s, nodes)
            condition_flow[0] = target_node[:id] if target_node
          end

          flow[node[:id]] = condition_flow unless condition_flow.empty?
        else
          # Regular node with next
          next_key = node_config[:next]

          if next_key && next_key.to_s != 'null'
            target_node = find_node_in_current_event(next_key.to_s, nodes)
            if target_node
              flow[node[:id]] = target_node[:id]
            else
              # Next node might be in next event (e.g., for webrequest/orchestration)
              # In that case, find_node_in_current_event returns nil, and we need to point to next event
              # But for webrequest/orchestration, this is already handled in partition building
            end
          end
        end
      end

      Rails.logger.info "Built flow for event #{event[:friendly_id]}: #{flow.inspect}"
      flow
    end

    def find_node_in_current_event(node_key, current_event_nodes)
      # Find node in current event nodes by friendly_id
      current_event_nodes.find { |n| n[:friendly_id] == node_key }
    end

    private

    def reset_builders
      @node_id_generator.reset
      @additional_config_builder.reset
    end

    def partition_path_into_events(path, node_keys)
      events = []
      current_event_nodes = []
      current_event = nil

      chars = path.chars
      index = 0
      while index < chars.length
        char = chars[index]
        library_key = node_keys[index]

        if char == 'E'
          if current_event
            events << { event: current_event, nodes: current_event_nodes }
            current_event_nodes = []
          end
          event_id = @node_id_generator.generate_id(:event)
          node_def = find_node_in_registries(library_key)

          if node_def
            is_hidden = node_def[:is_hidden]
            additional_config = node_def[:additional_config] || node_def['additional_config'] || {}

            current_event = {
              id: event_id,
              friendly_id: library_key,
              type: :event,
              label: node_def[:label] || library_key.to_s.humanize,
              data: node_def[:data] || {},
              is_hidden: is_hidden,
              additional_config: additional_config
            }
          end
          else
            node_type = char_to_type(char)
            node_id = @node_id_generator.generate_id(node_type)
            node_def = find_node_in_registries(library_key)

            if node_def
              clean_node_data = {
                type: node_type,
                label: node_def[:label] || library_key.to_s.humanize,
                config: node_def[:config] || {}
              }

              current_event_nodes << {
                id: node_id,
                friendly_id: library_key,
                type: node_type,
                label: clean_node_data[:label],
                data: clean_node_data,
                event_id: current_event[:id]
              }

              if ALLOWED_NODE_TYPES.include?(node_type)
                events << { event: current_event, nodes: current_event_nodes }
                current_event_nodes = []

                hidden_event_id = @node_id_generator.generate_id(:event)
                hidden_event_label = 'Response'
                hidden_event_type = case node_type
                                    when :webrequest
                                      3
                                    when :timer
                                      4
                                    when :orchestration
                                      2
                                    else
                                      1
                end

                current_event = {
                  id: hidden_event_id,
                  friendly_id: "#{library_key}_hidden_event",
                  type: :event,
                  label: hidden_event_label,
                  data: { events: [], performer: { type: 3 } },
                  is_hidden: true,
                  additional_config: { visible: 0, type: hidden_event_type }
                }
              end
            end
        end
        index += 1
      end
      events << { event: current_event, nodes: current_event_nodes } if current_event
      events
    end

    def build_workflow(scenario_data, event_partitions)
      event_partitions.size > 1
      all_event_ids = event_partitions.map { |ep| ep[:event][:id] }
      all_node_ids = event_partitions.flat_map { |ep| ep[:nodes].map { |n| n[:id] } }
      additional_config = @additional_config_builder.build_simple_config(all_event_ids.first, all_node_ids)
      event_configs = event_partitions.map.with_index do |event_partition, index|
        event = event_partition[:event]
        nodes = event_partition[:nodes]
        next_event = event_partitions[index + 1]&.dig(:event)

        # Build flow based on whether there's a next event
        flow_config =
          if nodes.empty?
            {}
          elsif next_event
            build_linear_flow_with_next_event(event[:id], nodes, next_event[:id], event)
          else
            build_linear_flow(event[:id], nodes, event)
          end
        event_additional_config = (event[:additional_config])
        node_configs = nodes.map { |node| @node_hash_builder.build_node_hash(node[:data], node[:id]) }

        {
          wf_node: event[:id],
          data: event[:data] || build_event_data(nil),
          flow: flow_config,
          label: event[:label] || event[:friendly_id].to_s.humanize,
          additional_config: event_additional_config,
          nodes: node_configs
        }
      end
      {
        name: scenario_data[:name] || 'Workflow',
        description: scenario_data[:description] || '',
        status: @default_status,
        position: 1,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        additional_config: additional_config,
        events: event_configs
      }
    end

    def build_linear_flow(event_id, nodes, event)
      return {} if nodes.empty?

      if event[:is_hidden] && nodes.any? && event[:additional_config][:type].eql?(0)
        flow = {}
        first_node_id = nodes.first[:id]
        flow[event[:id]] = { 1 => first_node_id }
      else
        flow = { event_id => nodes.first[:id] }
      end
      index = 0
      while index < nodes.length
        node = nodes[index]
        next_node = nodes[index + 1]

        if node[:type] == :condition
          flow[node[:id]] = { 1 => next_node[:id] } if next_node
        else
          flow[node[:id]] = next_node[:id] if next_node
        end
        index += 1
      end
      flow
    end

    def build_linear_flow_with_next_event(event_id, nodes, next_event_id, event)
      return {} if nodes.empty?

      if event[:is_hidden] && nodes.any? && event[:additional_config][:type].eql?(0)
        first_node_id = nodes.first[:id]
        flow = {}
        flow[event[:id]] = { 1 => first_node_id }
      else
        flow = { event_id => nodes.first[:id] }
      end

      index = 0
      while index < nodes.length
        node = nodes[index]
        next_node = nodes[index + 1]

        if node[:type] == :condition
          next_id = next_node ? next_node[:id] : next_event_id
          flow[node[:id]] = { 1 => next_id } if next_id
        else
          next_id = next_node ? next_node[:id] : next_event_id
          flow[node[:id]] = next_id if next_id
        end
        index += 1
      end

      flow
    end

    def char_to_type(char)
      CHAR_TO_TYPE.fetch(char) { raise ArgumentError, "Unknown path character: #{char}" }
    end

    def load_node_registries_once
      events_yaml = load_yaml_file('workflow_nodes/event_nodes.yml')
      conditions_yaml = load_yaml_file('workflow_nodes/condition_nodes.yml')
      actions_yaml = load_yaml_file('workflow_nodes/action_nodes.yml')
      readers_yaml = load_yaml_file('workflow_nodes/reader_nodes.yml')
      web_requests_yaml = load_yaml_file('workflow_nodes/webrequest_nodes.yml')
      timers_yaml = load_yaml_file('workflow_nodes/timer_nodes.yml')
      orchestration_yaml = load_yaml_file('workflow_nodes/orchestration_nodes.yml')
      expression_yaml = load_yaml_file('workflow_nodes/expression_nodes.yml')
      parser_yaml = load_yaml_file('workflow_nodes/parser_nodes.yml')

      {
        events: convert_to_hash(events_yaml, 'event_nodes'),
        conditions: convert_to_hash(conditions_yaml, 'condition_nodes'),
        actions: convert_to_hash(actions_yaml, 'action_nodes'),
        readers: convert_to_hash(readers_yaml, 'reader_nodes'),
        web_requests: convert_to_hash(web_requests_yaml, 'webrequest_nodes'),
        timers: convert_to_hash(timers_yaml, 'timer_nodes'),
        orchestrations: convert_to_hash(orchestration_yaml, 'orchestration_nodes'),
        expressions: convert_to_hash(expression_yaml, 'expression_nodes'),
        parser: convert_to_hash(parser_yaml, 'parser_nodes')
      }
    end

    def convert_to_hash(yaml_data, key)
      return {} unless yaml_data.is_a?(Hash)
      yaml_data[key] || yaml_data
    end

    def find_node_in_registries(key)
      @node_registries.values.each do |registry|
        node = registry[key] || registry[key.to_sym]
        if node
          result = symbolize_keys(node)
          result[:name] = key

          result = resolve_action_refs(result) if result[:type]&.to_sym == :action && result.dig(:config, :action_refs)

          return result
        end
      end

      action = @action_library.get(key)
      if action
        return {
          type: :action,
          name: key,
          config: action,
          label: key.split('.').map(&:humanize).join(' ')
        }
      end

      nil
    end

    def resolve_action_refs(action_node)
      action_refs = action_node.dig(:config, :action_refs)
      return action_node unless action_refs&.any?

      resolved_actions = action_refs.filter_map do |ref|
        action_def = @action_library.get(ref)
        if action_def
          action_def.dup
        else
          puts "Action ref not found: #{ref}"
          nil
        end
      end.compact

      config = action_node[:config].dup
      config.delete(:action_refs)
      config[:actions] = resolved_actions

      action_node.merge(config: config)
    end

    def build_event_data(event_def)
      event_def || {}
    end

    def load_yaml_file(relative_path)
      file_path = Rails.root.join('spec', 'fixtures', relative_path)
      return [] unless File.exist?(file_path)

      YAML.load_file(file_path) || []
    rescue StandardError => e
      puts "Error loading #{relative_path}: #{e.message}"
      []
    end

    def symbolize_keys(obj)
      case obj
      when Hash
        obj.transform_keys { |k| k.to_sym rescue k }.transform_values { |v| symbolize_keys(v) }
      when Array
        obj.map { |v| symbolize_keys(v) }
      else
        obj
      end
    end
  end
end
