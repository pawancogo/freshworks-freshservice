# frozen_string_literal: true

module Workflow
  class EventWorkflow
    attr_reader :workflow_base

    def initialize(wf_base)
      @workflow_base = wf_base
    end

    def flows
      workflow_base.events.pluck(:flow)
    end

    def blocks
      workflow_base.events.includes(:nodes)
    end

    def build_block(args)
      workflow_base.events.build(args)
    end

    def get_blocks
      workflow_base.events.group_by(&:wf_node)
    end

    def find_block(stage_id)
      workflow_base.events.find_by(wf_node: stage_id)
    end

    def type
      if workflow_base.scheduled?
        Workflow::Constants::SCHEDULED_WF_TYPE
      else
        Workflow::Constants::EVENT_BASED_WF_TYPE
      end
    end

    def subflow?
      false
    end

    def loop_block?
      false
    end
  end
end
