# frozen_string_literal: true
module InstanceManagement
  module Modules
    class TicketEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      private

      def module_name
        'ticket'
      end

      def instance_config_label(config)
        return config.title unless [:service_request_approval, :service_request_approved_or_rejected].include?(config.title.to_sym)
        config.title.to_s.gsub('service_request', 'ticket')
      end
    end
  end
end
