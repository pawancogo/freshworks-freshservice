# frozen_string_literal: true

module InstanceManagement
  module Modules
    class IttaskSubflowConfiguration < InstanceManagement::Modules::IttaskEventWorkflowConfiguration
      def workflow_type
        :subflow
      end
    end
  end
end
