# frozen_string_literal: true

require_relative '../workflows_helper'

module AutomatedWorkflowFramework
  class NodeHashBuilder
    include WorkflowsHelper

    def initialize
      @supported_types = [:action, :condition, :webrequest, :timer, :reader, :parser, :expression, :orchestration, :approval]
    end

    def build_node_hash(node_data, node_id)
      node_type = node_data[:type].to_sym
      raise ArgumentError, "Unsupported node type: #{node_type}" unless @supported_types.include?(node_type)
      send("build_#{node_type}_hash", node_data, node_id)
    end

    private

    def build_action_hash(node_data, node_id)
      config = node_data[:config]
      label = node_data[:label] || 'Action Node'
      target = config[:target] || 'ticket'
      actions = config[:actions] || []

      if actions.size == 1 && actions.first[:field] && actions.first[:value] && target == 'ticket'
        action = actions.first
        action_hash(node_id, 'ticket', label, action[:field], action[:value])
      else
        {
          wf_node: node_id,
          data: {
            target: target,
            actions: actions
          },
          label: label
        }
      end
    end

    def build_condition_hash(node_data, node_id)
      config = node_data[:config]
      label = node_data[:label] || 'Condition Node'

      {
        wf_node: node_id,
        label: label,
        data: config
      }
    end

    def build_webrequest_hash(node_data, node_id)
      config = node_data[:config]
      label = node_data[:label] || 'WebRequest Node'

      {
        wf_node: node_id,
        label: label,
        data: config
      }
    end

    def build_timer_hash(node_data, node_id)
      config = node_data[:config]
      label = node_data[:label] || 'Timer Node'

      {
        wf_node: node_id,
        data: config,
        label: label
      }
    end

    def build_reader_hash(node_data, node_id)
      config = node_data[:config]
      evaluate_on = config[:evaluate_on]
      {
        wf_node: node_id,
        data: {
          evaluate_type: config[:evaluate_type],
          evaluate_on: evaluate_on,
          order_by: config[:order_by] || 'ASC',
          sort_by: config[:sort_by] || 'created_at',
          label_id: config[:label_id] || '1',
          all: config[:all] || []
        },
        label: node_data[:label]
      }
    end

    def build_parser_hash(node_data, node_id)
      config = node_data[:config]
      label = node_data[:label] || 'Parser Node'

      { wf_node: node_id, data: config, label: label }
    end

    def build_expression_hash(node_data, node_id)
      config = node_data[:config]
      label = node_data[:label] || 'Expression Node'

      { wf_node: node_id, data: config, label: label }
    end

    def build_orchestration_hash(node_data, node_id)
      config = node_data[:config]
      label = node_data[:label] || 'Orchestration Node'

      {
        wf_node: node_id,
        data: config,
        label: label
      }
    end
  end
end
