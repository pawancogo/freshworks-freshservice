# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module EmailNotificationTemplates
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[
          use_msp_delegate_templates
          stage_notification_fallback_strategy
          stage_notification_template_params
        ].freeze
      end

      # MSP: Use MSP-specific templates for service request approvals
      def msp_use_msp_delegate_templates
        true
      end

      # ITSM: Use original templates
      def itsm_use_msp_delegate_templates
        false
      end

      # MSP: Use global fallback for stage notifications when workspace-specific notification is not found
      def msp_stage_notification_fallback_strategy
        :use_global_fallback
      end

      # ITSM: Don't use global fallback for stage notifications
      def itsm_stage_notification_fallback_strategy
        :no_fallback
      end

      # MSP: Use MSP-specific template parameters for stage notifications
      def msp_stage_notification_template_params(account, workspace_id)
        Seeds::Helpers::CommonItilEmailNotifications.requested_item_stage_change_requester_notification(account.id, workspace_id)
      end

      # ITSM: Use default template parameters for stage notifications
      def itsm_stage_notification_template_params(account, workspace_id)
        Itil::EmailNotification.requester_stage_notification(account, true, workspace_id)
      end
    end
  end
end
