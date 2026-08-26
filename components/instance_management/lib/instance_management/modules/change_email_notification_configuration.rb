# frozen_string_literal: true
module InstanceManagement
  module Modules
    class ChangeEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      private

      def module_name
        'change'
      end
    end
  end
end
