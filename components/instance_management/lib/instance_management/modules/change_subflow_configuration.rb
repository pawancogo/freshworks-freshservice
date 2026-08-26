# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ChangeSubflowConfiguration < InstanceManagement::Modules::ChangeEventWorkflowConfiguration
      def workflow_type
        :subflow
      end
    end
  end
end
