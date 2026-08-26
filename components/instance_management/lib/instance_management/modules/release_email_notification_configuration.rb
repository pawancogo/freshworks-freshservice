# frozen_string_literal: true
module InstanceManagement
  module Modules
    class ReleaseEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      private

      def module_name
        'release'
      end
    end
  end
end
