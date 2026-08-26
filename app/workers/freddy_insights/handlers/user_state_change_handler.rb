# frozen_string_literal: true
module FreddyInsights
  module Handlers
    class UserStateChangeHandler < BaseWorker
      sidekiq_options queue: :freddy_metrics, retry: 3, dead: true, failures: :exhausted

      def perform(args)
        FreddyInsights::Services::UserStateChangeService.new(
          user_id: args[:user_id],
          agent_change: args[:agent_change],
          params: args[:params]
        ).process
      rescue => e
        Rails.logger.error("Error in UserStateChangeHandler: #{e.message}")
      end
    end
  end
end
