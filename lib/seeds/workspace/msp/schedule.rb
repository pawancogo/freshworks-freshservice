# frozen_string_literal: true
module Seeds
  module Workspace
    module Msp
      class Schedule < Seeds::BaseFixture
        include Seeds::Helper::Schedule

        def seed
          seed_workspace_schedules([::Client::MSP_CLIENT_DISPLAY_ID])
        end
      end
    end
  end
end
