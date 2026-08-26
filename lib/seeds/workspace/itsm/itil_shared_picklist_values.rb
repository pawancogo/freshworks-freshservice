# frozen_string_literal: true
module Seeds
  module Workspace
    module Itsm
      class ItilSharedPicklistValues < Seeds::BaseFixture
        include Seeds::Helper::ItilSharedPicklistValues
        def seed
          seed_catalog_workspace_data([::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
        end
      end
    end
  end
end
