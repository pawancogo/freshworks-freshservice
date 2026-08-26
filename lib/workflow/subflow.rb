# frozen_string_literal: true

module Workflow
  class Subflow
    attr_reader :workflow_base

    def initialize(wf_base)
      @workflow_base = wf_base
    end

    def flows
      [workflow_base.subflow_defs.pluck(:flow), workflow_base.events.pluck(:flow)].flatten
    end

    def blocks
      [workflow_base.subflow_defs.includes(:nodes), workflow_base.events.includes(:nodes)].flatten
    end

    def build_block(args)
      return workflow_base.subflow_defs.build(args) if Workflow::SubflowDef::TYPES[:subflow] == args["wf_node"]
      workflow_base.events.build(args)
    end

    def get_blocks
      workflow_base.subflow_defs.group_by(&:wf_node).merge(workflow_base.events.group_by(&:wf_node))
    end

    def find_block(stage_id)
      return workflow_base.subflow_defs.find_by(wf_node: stage_id) if Workflow::SubflowDef::TYPES[:subflow] == stage_id.to_i
      workflow_base.events.find_by(wf_node: stage_id)
    end

    def type
      Workflow::Constants::SUBFLOW_TYPE
    end

    def subflow?
      true
    end

    def loop_block?
      false
    end
  end
end
