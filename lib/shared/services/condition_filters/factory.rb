# frozen_string_literal: true
module Shared
  module Services
    module ConditionFilters
      class Factory
        MODULE_NAME_TO_CLASS_MAP = {
          problem: 'Problem::Services::ConditionFilters::Base',
          current_user: 'Users::Services::ConditionFilters::CurrentUser',
          current_problem: 'Problem::Services::ConditionFilters::CurrentEntity',
          system: 'Shared::Services::ConditionFilters::System',
          ticket_task: 'Task::Services::ConditionFilters::TicketTask',
          current_ticket_task: 'Task::Services::ConditionFilters::CurrentTicketTask',
          change_task: 'Task::Services::ConditionFilters::ChangeTask',
          current_change_task: 'Task::Services::ConditionFilters::CurrentChangeTask',
          problem_task: 'Task::Services::ConditionFilters::ProblemTask',
          current_problem_task: 'Task::Services::ConditionFilters::CurrentProblemTask'
        }.freeze

        def self.build(module_name:, main_module:)
          mod_name = module_name.to_sym
          if mod_name == :current_entity
            Object.const_get(MODULE_NAME_TO_CLASS_MAP["current_#{main_module}".to_sym]).new
          else
            Object.const_get(MODULE_NAME_TO_CLASS_MAP[mod_name]).new
          end
        end
      end
    end
  end
end
