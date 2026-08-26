# frozen_string_literal: true
module InstanceManagement
  module Modules
    class CmdbEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      def notification_visibility_value(api_name)
        I18n.t('email_notification.module_type.asset', locale: current_user_language)
      end

      private

      def module_name
        'cmdb'
      end
    end
  end
end
