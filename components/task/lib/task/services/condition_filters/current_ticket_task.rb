# frozen_string_literal: true
module Task
  module Services
    module ConditionFilters
      class CurrentTicketTask < Task::Services::ConditionFilters::TicketTask
        private

        def module_name
          :current_entity
        end

        def current_module
          :ticket_task
        end

        def module_label
          I18n.t('js_translations.business_rules.filter_component.task_current_entity')
        end
      end
    end
  end
end
