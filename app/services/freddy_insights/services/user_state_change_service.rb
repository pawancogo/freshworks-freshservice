# frozen_string_literal: true
module FreddyInsights
  module Services
    class UserStateChangeService
      def initialize(user_id:, agent_change:, params:)
        @user = User.find(user_id)
        @agent_change = agent_change
        @params = params&.deep_symbolize_keys || {}
      end

      def process
        return unless any_state_changes?

        states = determine_privilege_states
        return if states.nil?

        FreddyInsights::InsightsSettingsMetrics.log_insights_permission(@user.id, states)
      rescue => e
        Rails.logger.error("[Freddy Insights] Error in UserStateChangeService: #{e.message}")
      end

      private

      def any_state_changes?
        @agent_change.present? || @params.key?(:deleted) || @params.key?(:via_forgot)
      end

      def privileges_activation_required?
        (@agent_change && @agent_change[1] == true) || # converted to agent
          @params[:deleted] == false # reactivating
      end

      def privileges_deactivation_required?
        (@agent_change && @agent_change[1] == false) || # converted to requester
          @params[:deleted] == true || # deactivating
          @params[:via_forgot] # forgotten
      end

      def active_privileges
        {
          has_ai_insights: @user.ai_freddy_insights_privilege?,
          has_analytics_manage: @user.analytics_manage_tickets_privilege?
        }
      end

      def inactive_privileges
        {
          has_ai_insights: false,
          has_analytics_manage: false
        }
      end

      def determine_privilege_states
        if privileges_activation_required?
          active_privileges
        elsif privileges_deactivation_required?
          inactive_privileges
        end
      end
    end
  end
end
