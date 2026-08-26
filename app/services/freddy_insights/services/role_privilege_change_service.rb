# frozen_string_literal: true
module FreddyInsights
  module Services
    class RolePrivilegeChangeService
      def initialize(user_ids)
        @users = User.where(id: user_ids)
      end

      def process
        @users.each do |user|
          states = {
            has_ai_insights: user.ai_freddy_insights_privilege?,
            has_analytics_manage: user.analytics_manage_tickets_privilege?
          }

          FreddyInsights::InsightsSettingsMetrics.log_insights_permission(user.id, states)
        end
      rescue => e
        Rails.logger.error("[Freddy Insights] Error in RolePrivilegeChangeService: #{e.message}")
      end
    end
  end
end
