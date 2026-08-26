# frozen_string_literal: true
module Workflow
  class Loop < Subflow
    def type
      Workflow::Constants::LOOP_BLOCK_TYPE
    end

    def loop_block?
      true
    end

    def for_loop?
      loop_block = workflow_base.subflow_defs.find_by(wf_node: Workflow::SubflowDef::TYPES[:for_loop])
      loop_block.present?
    end

    def do_while_loop?
      loop_block = workflow_base.subflow_defs.find_by(wf_node: Workflow::SubflowDef::TYPES[:do_while_loop])
      loop_block.present?
    end

    def build_block(args)
      return workflow_base.subflow_defs.build(args) if [Workflow::SubflowDef::TYPES[:for_loop], Workflow::SubflowDef::TYPES[:do_while_loop]].include?(args["wf_node"])
      workflow_base.events.build(args)
    end

    def find_block(stage_id)
      return workflow_base.subflow_defs.find_by(wf_node: stage_id) if [Workflow::SubflowDef::TYPES[:for_loop], Workflow::SubflowDef::TYPES[:do_while_loop]].include?(stage_id.to_i)
      workflow_base.events.find_by(wf_node: stage_id)
    end
  end
end
