# frozen_string_literal: true

module Seeds
  module Workspace
    module Msp
      class CollaborationConfig < Seeds::BaseFixture
        include Seeds::Helper::Collaboration

        def seed
          # Remove this check when MSP multi-tenancy is implemented
          return unless current_workspace.display_id == Client::MSP_CLIENT_DISPLAY_ID

          create_collaboration_config
        end

        private

        def create_collaboration_config
          ::Config.create!(
            config_type: ::Config::TYPES[:collaboration],
            config: settings,
            workspace_id: current_workspace.display_id
          )
        end
      end
    end
  end
end
