# frozen_string_literal: true
module Workflow
  class WorkflowValidator
    NOT_ALLOWED_LEAF_NODES = %i[reader condition parser expression].freeze
    include ::Workflow::NodeLimitHelper
    require 'set'
    def initialize(workflow)
      @workflow = workflow
    end

    def invalid_workflow?(flow, root_node_id, visited = ::Set.new)
      return false if visited.include?(root_node_id)
      visited << root_node_id

      value = flow[root_node_id]
      case value
      when ::Hash
        value.values.any? { |child| invalid_workflow?(flow, child, visited) }
      when ::Integer
        invalid_workflow?(flow, value, visited)
      else
        ::Workflow::WorkflowValidator::NOT_ALLOWED_LEAF_NODES.include?(node_type(root_node_id))
      end
    end

    def valid?
      fetch_event_workflow_loop_blocks
    end

    def fetch_event_workflow_loop_blocks
      return true unless nodes_with_mappings?
      loop_workflows = find_loop_blocks_from_references
      validate_loop_blocks(loop_workflows)
    end

    private

    def nodes_with_mappings?
      referenced_subflow_ids.any?
    end

    def referenced_subflow_ids
      @referenced_workflows = @workflow.nodes
        .includes(:node_mapping)
        .filter_map { |node| node.node_mapping&.subflow_id }
        .uniq
    end

    def find_loop_blocks_from_references
      return [] if @referenced_workflows.empty?

      ::Workflow::WfBase.where(
        id: @referenced_workflows,
        workflow_type: ::Workflow::TYPES[:loop_block]
      )
    end

    def validate_loop_blocks(loop_workflows)
      return true if loop_workflows.empty?
      loop_workflows.each do |workflow|
        composite_workflow = ::Workflow::ModuleFactory.get_composite_workflow(workflow)
        composite_workflow.blocks.each do |block|
          return false if block.flow.blank? || invalid_workflow?(block.flow, block.wf_node)
        end
      end
      true
    end
  end
end
