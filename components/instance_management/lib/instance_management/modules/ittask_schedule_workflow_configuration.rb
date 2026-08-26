# frozen_string_literal: true

module InstanceManagement
  module Modules
    class IttaskScheduleWorkflowConfiguration < InstanceManagement::Modules::IttaskEventWorkflowConfiguration
      def workflow_type
        :schedule
      end
    end
  end
end
