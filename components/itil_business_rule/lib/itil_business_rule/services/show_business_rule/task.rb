# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ShowBusinessRule
      class Task < ItilBusinessRule::Services::ShowBusinessRule::Base
        def initialize(config_id:, main_module:)
          @main_module = main_module
          super(config_id: config_id)
        end

        private

        def module_name
          @main_module
        end

        def meta_fields_list
          WorkspaceStrategies::Helpers::BusinessRule.fetch(:meta_fields)
        end
      end
    end
  end
end
