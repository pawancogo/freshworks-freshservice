# frozen_string_literal: true
module FreddyInsights
  module Handlers
    class RolePrivilegeChangeHandler < BaseWorker
      sidekiq_options queue: :freddy_metrics, retry: 3, dead: true, failures: :exhausted

      def perform(args)
        FreddyInsights::Services::RolePrivilegeChangeService.new(
          args[:user_ids]
        ).process
      rescue => e
        Rails.logger.error("[Freddy Insights] Error in RolePrivilegeChangeHandler: #{e.message}")
      end
    end
  end
end
