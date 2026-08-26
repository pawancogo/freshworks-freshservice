# frozen_string_literal: true
module Problem
  module Services
    module BusinessRule
      module Validators
        class FeatureValidator < ItilBusinessRuleCore::FeatureValidator
          private

          def module_specific_validation?
            current_account.itil_enabled? && !options[:is_mobile]
          end
        end
      end
    end
  end
end
