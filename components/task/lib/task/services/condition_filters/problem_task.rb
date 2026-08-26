# frozen_string_literal: true
module Task
  module Services
    module ConditionFilters
      class ProblemTask < Shared::Services::ConditionFilters::Base
        FIELDS_TO_REJECT = Set.new(%i[workspace_id])

        def initialize(account: Account.current)
          @account = account
          super()
        end

        def conditions_data
          load_conditions
          @module_data
        end

        private

        def module_name
          :problem_task
        end

        def fields_in_module
          @account.problem_task_form.active_fields.reject { |field| FIELDS_TO_REJECT.include?(field.name.to_sym) }
        end

        def module_label
          I18n.t('js_translations.business_rules.filter_component.task')
        end

        def meta_fields_present?
          true
        end

        def meta_fields_detailed_info
          workspace_meta_info
        end
      end
    end
  end
end
