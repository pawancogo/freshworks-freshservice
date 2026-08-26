# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ExecutorConfigs
      class CustomFieldHandlerFactory
        MODULE_NAME_TO_CLASS_MAP = {
          problem: 'ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Problem',
          task: 'ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Task'
        }

        def self.build(params:)
          Object.const_get(MODULE_NAME_TO_CLASS_MAP[module_type(params)]).new(params: params)
        end

        private

        def self.module_type(params)
          ::ItilBusinessRule::Constants::TASK_MODULES.include?(params[:module_type]) ? :task : params[:module_type]
        end
      end
    end
  end
end
