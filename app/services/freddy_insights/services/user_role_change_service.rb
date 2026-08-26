# frozen_string_literal: true
module FreddyInsights
  module Services
    class UserRoleChangeService
      def initialize(user_id:, role_changes:)
        @user = User.find(user_id)
        @role_changes = role_changes&.deep_symbolize_keys
      end

      def process
        return if @role_changes.blank?

        previous_roles, current_roles = role_changes
        previous_role_states = role_privilege_states(previous_roles)
        current_role_states = role_privilege_states(current_roles)

        return unless states_changed?(previous_role_states, current_role_states)

        FreddyInsights::InsightsSettingsMetrics.log_insights_permission(@user.id, current_role_states)
      rescue => e
        Rails.logger.error("[Freddy Insights] Error in UserRoleChangeService: #{e.message}")
      end

      private

      def role_changes
        [previous_roles, current_roles]
      end

      def current_role_ids
        @user.user_roles.pluck(:role_id)
      end

      def role_ids_to_remove
        @role_changes[:remove]&.map { |role| role[:id] } || []
      end

      def role_ids_to_add
        @role_changes[:add]&.map { |role| role[:id] } || []
      end

      def previous_roles
        Role.where(id: current_role_ids - role_ids_to_add + role_ids_to_remove)
      end

      def current_roles
        Role.where(id: current_role_ids - role_ids_to_remove + role_ids_to_add)
      end

      def role_privilege_states(roles)
        {
          has_ai_insights: roles.any? { |role| role.abilities.include?(:ai_freddy_insights) },
          has_analytics_manage: roles.any? { |role| role.report_abilities.include?(:analytics_manage_tickets) }
        }
      end

      def states_changed?(previous_role_states, current_role_states)
        previous_role_states[:has_ai_insights] != current_role_states[:has_ai_insights] ||
          previous_role_states[:has_analytics_manage] != current_role_states[:has_analytics_manage]
      end
    end
  end
end
