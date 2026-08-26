# frozen_string_literal: true

module Ticket
  module CentralChangesUtility
    # Don't use Instance Variables in this class
    def self.add_assignment_via_route_service(central_changes, assignment_policy)
      central_changes = {responder_id: [nil, nil], responder_name: ['No Agent', 'No Agent']} if central_changes.empty?
      central_changes[:system_changes] ||= []
      central_changes[:system_changes] << { changes: {} } if central_changes[:system_changes].first.nil?
      central_changes[:system_changes][-1].deep_merge!({
      changes: {
        assigned_to_agent: {
          id: central_changes.dig(:responder_id, 1),
          name: central_changes.dig(:responder_name, 1),
          suggested_via_route_service: true,
          policy_id: assignment_policy.id,
          policy_name: assignment_policy.name,
          workspace_id: assignment_policy.workspace_id
        }
      }
    })
      central_changes
    end
  end
end
