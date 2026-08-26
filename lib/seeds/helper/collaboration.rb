# frozen_string_literal: true

module Seeds
  module Helper
    module Collaboration
      def settings
        {
          ms_teams: { enabled: true, allow_channel_creation: true },
          slack: { enabled: true }
         }
      end
    end
  end
end
