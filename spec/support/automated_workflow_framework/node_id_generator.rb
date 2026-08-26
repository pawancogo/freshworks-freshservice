# frozen_string_literal: true
module AutomatedWorkflowFramework
  class NodeIdGenerator
    NODE_TYPE_BASE_IDS = {
      event: 1,              # Event nodes always start at 1
      action: 40000,         # Action nodes: 40001, 40002, etc.
      condition: 20000,      # Condition nodes: 20001, 20002, etc.
      webrequest: 55000,     # WebRequest nodes: 55001, 55002, etc.
      timer: 80000,          # Timer nodes: 80001, 80002, etc.
      reader: 60000,         # Reader nodes: 60001, 60002, etc.
      parser: 50000,         # Parser nodes: 65001, 65002, etc.
      expression: 65000,     # Expression nodes: 70001, 70002, etc.
      orchestration: 70000 # Orchestration nodes: 90001, 90002, etc
    }.freeze

    def initialize
      @counters = Hash.new(0)
    end

    def generate_id(node_type)
      node_type = node_type.to_sym

      raise ArgumentError, "Unknown node type: #{node_type}" unless NODE_TYPE_BASE_IDS.key?(node_type)

      if node_type == :event
        @counters[node_type] += 1
        return NODE_TYPE_BASE_IDS[:event] + (@counters[node_type] - 1)
      end

      @counters[node_type] += 1
      NODE_TYPE_BASE_IDS[node_type] + @counters[node_type]
    end

    def reset
      @counters.clear
    end

    def peek_next_id(node_type)
      node_type = node_type.to_sym
      return NODE_TYPE_BASE_IDS[:event] if node_type == :event

      NODE_TYPE_BASE_IDS[node_type] + @counters[node_type] + 1
    end

    def self.supported_node_types
      NODE_TYPE_BASE_IDS.keys - [:event]
    end
  end
end
