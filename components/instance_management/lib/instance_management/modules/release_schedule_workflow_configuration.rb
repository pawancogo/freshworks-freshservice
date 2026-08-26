# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ReleaseScheduleWorkflowConfiguration < InstanceManagement::Modules::ReleaseEventWorkflowConfiguration

      def workflow_type
        :schedule
      end
    end
  end
end
