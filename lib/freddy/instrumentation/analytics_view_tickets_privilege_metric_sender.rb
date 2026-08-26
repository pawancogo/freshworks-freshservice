# frozen_string_literal: true
module Freddy
  module Instrumentation
    class AnalyticsViewTicketsPrivilegeMetricSender
      def initialize(role:)
        @role = role
      end

      def call
        return unless report_privileges_changes.include?(:analytics_view_tickets)
        @role.users_with_agents.each do |user|
          context_type = Freddy::CopilotConstants::CONTEXT_TYPES[:USER_PRIVILEGE_ACCESS]
          # DEPRECATE: Remove VirtualAgent::Metrics after Copilot migration
          VirtualAgent::Metrics.new(type: context_type, params: metric_payload(user.id), source: :freshservice).call
          Copilot::Metrics.new(type: context_type, params: metric_payload(user.id), source: :freshservice).call
          send_copilot_analytics(user)
        end
      rescue StandardError => e
        Rails.logger.error("Error while sending metric #{e.message}\n#{e.backtrace.join("\n")}")
      end

      def metric_payload(user_id)
        {
          user_id: user_id,
          analytics_view_tickets: @role.report_abilities.include?(:analytics_view_tickets)
        }
      end
      def report_privileges_changes
        @report_privileges_changes ||= begin
                                 return [] if @role.previous_changes[:report_privileges].blank?
                                 privileged_removed = @role.previous_report_abilities - @role.report_abilities
                                 privileges_added = @role.report_abilities - @role.previous_report_abilities
                                 privileged_removed + privileges_added
                               end
      end

      private

      def send_copilot_analytics(user)
        return unless user&.copilot_abilities_role?

        model_properties = {
          id: user.id,
          feature_type: Freddy::CopilotConstants::FEATURE_TYPES[:USER_PRIVILEGE_ACCESS],
          feature_type_id: Freddy::CopilotConstants::FEATURE_TYPE_IDS[:user_privilege_access],
          action: Freddy::CopilotConstants::USER_PRIVILEGE_ACCESS_ACTIONS[:ANALYTICS_VIEW_TICKETS_PRIVILEGE_CHANGED],
          module_id: user.id,
          module_name: 'User',
          copilot_usage_workspace: user.agent&.primary_workspace_id
        }
        Freddy::GenerativeAi::PushToCentral.new(model_properties: model_properties).call
      rescue StandardError => e
        Rails.logger.error("Failed to send analytics view tickets privilege analytics: #{e.message}")
      end
    end
  end
end
