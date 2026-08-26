# frozen_string_literal: true
module InstanceManagement
  module Modules
    class ProblemEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      private

      def module_name
        'problem'
      end
    end
  end
end
