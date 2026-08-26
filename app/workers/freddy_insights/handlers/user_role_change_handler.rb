# frozen_string_literal: true
module FreddyInsights
  module Handlers
    class UserRoleChangeHandler < BaseWorker
      sidekiq_options queue: :freddy_metrics, retry: 3, dead: true, failures: :exhausted

      def perform(args)
        FreddyInsights::Services::UserRoleChangeService.new(
          user_id: args[:user_id],
          role_changes: args[:role_changes]
        ).process
      rescue => e
        Rails.logger.error("[Freddy Insights] Error in UserRoleChangeHandler: #{e.message}")
      end
    end
  end
end
