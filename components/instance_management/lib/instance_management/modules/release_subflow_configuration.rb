# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ReleaseSubflowConfiguration < InstanceManagement::Modules::ReleaseEventWorkflowConfiguration
      def workflow_type
        :subflow
      end
    end
  end
end
