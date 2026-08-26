# frozen_string_literal: true
module InstanceManagement
  module Modules
    class TaskEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      private

      def module_name
        'task'
      end
    end
  end
end
