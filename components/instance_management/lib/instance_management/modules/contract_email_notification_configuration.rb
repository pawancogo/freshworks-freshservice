# frozen_string_literal: true
module InstanceManagement
  module Modules
    class ContractEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      def notification_visibility_value(api_name)
        I18n.t('email_notification.module_type.contract', locale: current_user_language)
      end

      private

      def module_name
        'contract'
      end
    end
  end
end
