# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ShowBusinessRule
      class Problem < ItilBusinessRule::Services::ShowBusinessRule::Base
        private

        def module_name
          :problem
        end

        def meta_fields_list
          WorkspaceStrategies::Helpers::BusinessRule.fetch(:meta_fields)
        end
      end
    end
  end
end
