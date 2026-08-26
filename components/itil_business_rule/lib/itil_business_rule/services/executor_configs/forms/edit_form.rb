# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ExecutorConfigs
      module Forms
        class EditForm < Base
          SHOW_HIDE_ACTIONS = %w(show hide).freeze

          def executor_configs_as_json
            rules = load_rules
            post_process(rules)
            rules
          end

          private

          def post_process(rules)
            filter_actions_list = field_handler.filter_br_actions? ? SHOW_HIDE_ACTIONS : nil
            field_handler.handle_custom_fields(rules)
            filter_actions(rules, filter_actions_list) if filter_actions_list
          end

          def filter_actions(rules, action_names)
            rules.each do |rule|
              action_array = rule.dig('action_data', 'action')
              next unless action_array
              rule['action_data']['action'] = action_array.select { |h| action_names.include?(h['property']) }
            end
          end
        end
      end
    end
  end
end
