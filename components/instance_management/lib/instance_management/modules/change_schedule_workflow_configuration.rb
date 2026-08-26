# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ChangeScheduleWorkflowConfiguration < InstanceManagement::Modules::ChangeEventWorkflowConfiguration

      def workflow_type
        :schedule
      end
    end
  end
end
