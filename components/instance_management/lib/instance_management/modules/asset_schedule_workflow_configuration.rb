# frozen_string_literal: true

module InstanceManagement
  module Modules
    class AssetScheduleWorkflowConfiguration < InstanceManagement::Modules::AssetEventWorkflowConfiguration
      private

      def workflow_type
        :schedule
      end
    end
  end
end
