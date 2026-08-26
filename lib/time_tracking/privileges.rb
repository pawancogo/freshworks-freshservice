# frozen_string_literal: true

module TimeTracking
  module Privileges
    extend self, Channel::Privileges

    # @overridden
    # This method is used to define the privileges for time tracking service.
    def privileges
      @privileges ||= YAML.load_file(Rails.root.join('config/time_tracking_service_privileges.yml'))
    end
  end
end
