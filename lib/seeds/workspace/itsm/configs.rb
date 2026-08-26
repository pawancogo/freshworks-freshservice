# frozen_string_literal: true

module Seeds
  module Workspace
    module Itsm
      class Configs < Seeds::BaseFixture
        include Seeds::Helper::Configs

        def seed
          return if current_workspace.cloned_workspace?
          template_type = Current.workspace_creation_seeding[:template_type]
          send("seed_#{template_type}_workspace_data_configs")
          seed_skillset_config
        end
      end
    end
  end
end
