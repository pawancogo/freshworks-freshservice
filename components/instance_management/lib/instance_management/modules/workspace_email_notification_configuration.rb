# frozen_string_literal: true
module InstanceManagement
  module Modules
    class WorkspaceEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      private

      def module_name
        'workspace'
      end

      def module_name_url
        'ticket'
      end
    end
  end
end
