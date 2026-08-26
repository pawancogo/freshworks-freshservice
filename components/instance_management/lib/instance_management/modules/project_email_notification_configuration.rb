# frozen_string_literal: true
module InstanceManagement
  module Modules
    class ProjectEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      def notification_visibility_value(api_name)
        I18n.t('email_notification.module_type.project', locale: current_user_language)
      end

      private

      def module_name
        'project'
      end
    end
  end
end
