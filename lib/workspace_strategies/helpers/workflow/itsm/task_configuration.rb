# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Workflow
      module Itsm
        module TaskConfiguration
          extend Va::WorkflowStrategyHelperMethods
          extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
          extend BaseConfiguration
          extend self

          private

          def allowed_keys
            @allowed_keys ||= (BaseConfiguration.send(:allowed_keys) + %i(task_event_data task_filter_data task_action_for)).freeze
          end

          def itsm_task_event_data(event_name, options: {})
            case event_name
            when :workspace_id
              workflow_workspace_data(options)[:event]
            end
          end

          def itsm_task_filter_data(filter_name, options: {})
            case filter_name
            when :workspace_id
              workflow_workspace_data(options)[:condition]
            end
          end

          def itsm_task_action_for(action_name, options: {})
            case action_name
            when :workspace_id
              workflow_workspace_data(options)[:action]
            end
          end
        end
      end
    end
  end
end
