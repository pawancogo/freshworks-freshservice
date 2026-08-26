# frozen_string_literal: true

module Seeds
  module Account
    module Itsm
      class CollaborationConfig < Seeds::BaseFixture
        include Seeds::Helper::Collaboration

        def seed
          ::Config.collaboration = settings
        end
      end
    end
  end
end
