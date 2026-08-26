# frozen_string_literal: true
module InstanceManagement
  module Modules
    class StatusPageEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      def notification_visibility_value(api_name)
        if visibility(api_name).eql?('agent_only')
          I18n.t('email_notification.module_type.agent_only', locale: current_user_language)
        else
          I18n.t('email_notification.module_type.subscriber_requester_notification', locale: current_user_language)
        end
      end

      private

      def module_name
        'status_page'
      end
    end
  end
end
