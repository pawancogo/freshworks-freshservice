# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ProblemSubflowConfiguration < InstanceManagement::Modules::ProblemEventWorkflowConfiguration
      def workflow_type
        :subflow
      end
    end
  end
end
