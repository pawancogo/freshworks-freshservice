# frozen_string_literal: true
module Problem
  module Services
    module ConditionFilters
      class CurrentEntity < Problem::Services::ConditionFilters::Base
        private

        def module_name
          :current_entity
        end

        def current_module
          :problem
        end

        def module_label
          I18n.t('js_translations.business_rules.filter_component.problem_current_entity')
        end
      end
    end
  end
end
