# frozen_string_literal: true
module Seeds
  module Workspace
    module Msp
      class ItilSharedPicklistValues < Seeds::BaseFixture
        include Seeds::Helper::ItilSharedPicklistValues
        def seed
          seed_catalog_workspace_data([::Client::MSP_CLIENT_DISPLAY_ID])
        end
      end
    end
  end
end
