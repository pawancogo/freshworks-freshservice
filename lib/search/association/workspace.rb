# frozen_string_literal: true
module Search
  module Association
    module Workspace
      class << self
        def update_association?(workspace)
          workspace.previous_changes&.key?(:name) || workspace.previous_changes&.key?(:state)
        end

        def fetch_custom_write_params(workspace)
          {
            conditions: {
              tickets: ::Ticket::Search::WriteHelper.workspace_write_conditions(workspace.display_id),
              itil_changes: ::Change::Search::WriteHelper.workspace_write_conditions(workspace.display_id),
              releases: ::Release::Search::WriteHelper.workspace_write_conditions(workspace.display_id)
            },
            value: workspace.display_id
          }
        end
      end
    end
  end
end
