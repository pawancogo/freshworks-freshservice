# frozen_string_literal: true
module Shared
  module Services
    module ConditionFilters
      class FieldsPresenterService
        MODULE_NAME_TO_CLASS_MAP = {
          problem: 'Problem::Services::ConditionFilters::Presenters::Fields',
          current_user: 'Users::Services::ConditionFilters::Presenters::Fields',
          task: 'Task::Services::ConditionFilters::Presenters::Fields'
        }.freeze

        def self.build(field:, module_name:)
          module_name = module_name.to_sym
          module_name = :task if Shared::Services::Constants::TASK_MODULES.include?(module_name)
          Object.const_get(MODULE_NAME_TO_CLASS_MAP[module_name]).new(field: field)
        end
      end
    end
  end
end
