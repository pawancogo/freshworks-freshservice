# frozen_string_literal: true

module Ams
  class TicketService
    class WorkflowActionsService < ApplicationService
      attr_reader :workflow_actions, :ticket, :workspace_id

      def initialize(ticket:, workflow_actions:, workspace_id:)
        @ticket = ticket
        @workflow_actions = workflow_actions
        @workspace_id = workspace_id
      end

      def call
        assign_workflow_actions
        ticket
      end

      private

      #   List of workflow actions:
      #     1. update_to_ms
      #     2. append_to_ms
      #     3. remove_to_ms
      #     4. update_to_lf
      #   Action hash structure:
      #    [
      #     {
      #      name: 'mstf_01',
      #      value: ['1', '2'],
      #      setter: 'update_to_ms'
      #     },
      #     {
      #      name: 'mstf_01',
      #      value: ['1', '2'],
      #      setter: 'append_to_ms'
      #     },
      #     {
      #      name: 'mstf_01',
      #      value: ['1', '2'],
      #      setter: 'remove_to_ms'
      #     },
      #     {
      #      name: 'lf_bigint_01',
      #      value: '1',
      #      setter: 'update_to_lf'
      #     }
      #    ]
      def assign_workflow_actions
        workflow_actions.each_value do |action_hash|
          next unless action_hash.key?(:setter)

          ticket.safe_send("#{action_hash[:setter]}=", action_hash)
        end
      end
    end
  end
end
