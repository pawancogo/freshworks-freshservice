# frozen_string_literal: true

module Workflow
  class ClearSubflowApprovals < BaseWorker
    sidekiq_options queue: :clear_subflow_approvals
    include Workflow::ApprovalSetsHelper

    def perform(args)
      Rails.logger.info "Workflow::ClearSubflowApprovals Args - #{args.inspect}"
      update_dependencies(args[:workflow_id])
    end

    private

    def update_dependencies(workflow_id)
      Rails.logger.info("Processing approval dependencies for workflow with id: #{workflow_id}")
      workflow = Account.current.workflows.find_by(id: workflow_id)
      return if workflow.nil?
      approval_events = get_approval_events(workflow)
      return unless approval_events[:ids].any?
      Rails.logger.info "Clearing approvals for subflow <-> workflow with id: #{workflow_id}, subflow_node_ids: #{approval_events[:subflow_node_ids]}, approval_event_ids: #{approval_events[:ids]}"
      params = { filter_attributes: { wf_event_id: approval_events[:ids], additional_data: { workflow: { subflow_node_id: approval_events[:subflow_node_ids] } } }, values_to_update: { wf_event_id: nil, wf_jid: nil, additional_data: nil } }
      clear_wf_event_from_approval_sets(params)
    end

    def get_approval_events(workflow)
      approval_event_ids = Set.new([])
      subflow_node_ids = []

      subflow_nodes = workflow.nodes.subflows.includes(node_mapping: { workflow: :events })

      subflow_nodes.each do |subflow_node|
        current_subflow = subflow_node.node_mapping&.workflow
        next if current_subflow.nil?

        current_approval_event_ids = current_subflow.events.filter_map { |event| event.id if event.approval_event? }
        next if current_approval_event_ids.empty?

        approval_event_ids.merge(current_approval_event_ids)
        subflow_node_ids << subflow_node.id
      end
      { ids: approval_event_ids.to_a, subflow_node_ids: subflow_node_ids }
    end
  end
end
