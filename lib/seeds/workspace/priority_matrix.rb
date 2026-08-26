# frozen_string_literal: true
module Seeds
  module Workspace
    class PriorityMatrix < Seeds::BaseFixture
      def seed
        priority_matrix = ::PriorityMatrix.new(
          priority_values: ::TicketConstants::URGENCY_IMPACT_VALUES,
          enabled: ::WorkspaceStrategies::Helpers::PriorityMatrix.fetch('seed_enabled_status'),
          impact_switch: false,
          workspace_id: current_workspace.display_id,
          account_id: current_account.id
        )
        ::PriorityMatrix.import!([priority_matrix], validate: false, on_duplicate_key_update: [:workspace_id])
        priority_matrix.clear_cache
      end
    end
  end
end
