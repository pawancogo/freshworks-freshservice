# frozen_string_literal: true
module InstanceManagement
  module Modules
    class OncallSchedulingEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      private

      def module_name
        'oncall_scheduling'
      end
    end
  end
end
