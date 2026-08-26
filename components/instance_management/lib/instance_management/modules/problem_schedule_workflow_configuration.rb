# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ProblemScheduleWorkflowConfiguration < InstanceManagement::Modules::ProblemEventWorkflowConfiguration

      def workflow_type
        :schedule
      end
    end
  end
end
