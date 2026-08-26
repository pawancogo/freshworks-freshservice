# frozen_string_literal: true

module Erm
  module Migrate
    class EmbTimesheetApprovals
      def self.execute!(args = {})
        begin
          Seeds::FixtureHandler.seed(:account, ['time_tracking_configs'])
          true
        rescue => ex
          Rails.logger.error("TimeTrackingConfigs seeding failed for account #{Account.current.id}: #{ex.message}")
          false
        end
      end
    end
  end
end
