# frozen_string_literal: true
module Freddy
  module Instrumentation
    class FreddyInsightPrivilegeMetricSender
      def initialize(privilege:)
        @privilege = privilege
      end

      def call
        return unless freddy_insights_privilege_changed?

        # DEPRECATE: Remove VirtualAgent::Metrics after Copilot migration
        VirtualAgent::Metrics.new(type: 'user_privilege_access', params: metric_payload, source: :freshservice).call
        Copilot::Metrics.new(type: 'user_privilege_access', params: metric_payload, source: :freshservice).call
        send_copilot_analytics
      rescue StandardError => e
        Rails.logger.error("Error while sending metric #{e.message}\n#{e.backtrace.join("\n")}")
      end

      def freddy_insights_privilege_changed?
        delta_privileges.include?(:ai_freddy_insights) || delta_privileges.include?(:freddy_insights)
      end

      def metric_payload
        {
          user_id: @privilege.user_id,
          ai_freddy_insights: @privilege.abilities.include?(:ai_freddy_insights)
        }
      end

      def delta_privileges
        @_delta_privileges ||= begin
                                 return [] if @privilege.previous_changes[:privileges_adv].blank?
                                 privileged_removed = @privilege.old_abilities - @privilege.abilities
                                 privileges_added = @privilege.abilities - @privilege.old_abilities
                                 privileged_removed + privileges_added
                               end
      end

      private

      def send_copilot_analytics
        user = @privilege.user
        return unless user&.copilot_abilities_role?

        model_properties = {
          id: user.id,
          feature_type: 'User Privilege Access',
          feature_type_id: Freddy::CopilotConstants::FEATURE_TYPE_IDS[:user_privilege_access],
          action: 'freddy_insights_privilege_changed',
          module_id: user.id,
          module_name: 'User',
          copilot_usage_workspace: @privilege.workspace_id
        }
        Freddy::GenerativeAi::PushToCentral.new(model_properties: model_properties).call
      rescue StandardError => e
        Rails.logger.error("Failed to send freddy insights privilege analytics: #{e.message}")
      end
    end
  end
end
