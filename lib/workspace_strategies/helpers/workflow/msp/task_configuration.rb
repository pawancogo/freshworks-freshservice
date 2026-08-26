# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Workflow
      module Msp
        module TaskConfiguration
          extend Va::WorkflowStrategyHelperMethods
          extend LookupDataHelperMethods
          extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
          extend BaseConfiguration
          extend self

          private

          def allowed_keys
            @allowed_keys ||= (BaseConfiguration.send(:allowed_keys) + %i(task_event_data task_filter_data task_action_for)).freeze
          end

          def msp_task_event_data(_event_name, options: {}); end

          def msp_task_filter_data(_filter_name, options: {}); end

          def msp_task_action_for(_action_name, options: {}); end
        end
      end
    end
  end
end
