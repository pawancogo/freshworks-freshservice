# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ExecutorConfigs
      module Forms
        class NewForm < Base
          def executor_configs_as_json
            rules = load_rules
            field_handler.handle_custom_fields(rules)
            rules
          end
        end
      end
    end
  end
end
