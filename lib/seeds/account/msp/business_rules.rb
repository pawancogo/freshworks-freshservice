# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class BusinessRules < Seeds::BaseFixture
        include ::BusinessRules::Constants

        def seed
          return if current_account.cloned_account? || !current_account.br_system_action_enabled?
          seed_business_rules
        end

        private

        def seed_business_rules
          BusinessRule.seed(:name, :account_id) do |s|
            s.account_id = current_account.id
            s.name = 'Mandate resolution note on resolving tickets'
            s.module_type = MODULE_TYPE[:ticket]
            s.user_type = USER_TYPE[:agent]
            s.form_type = FORM_TYPE[:edit_form]
            s.rule_type = RULE_TYPE[:both]
            s.state = STATE[:inactive]
            s.position = 1
            s.flags = FLAGS[:is_reversible] | BR_ACTION_FLAG_MAPPING["default"]
            s.workspace_id = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            s.rule_data = {'action_data' => {'action' => [{'name' => %w[resolution_notes_data], 'property' => 'mandate'}]}, 'condition_data' => {'all' => [{'name' => 'status', 'value' => Ticket::TicketField::TicketStatus::RESOLVED_STATUSES, 'operator' => 'includes', 'evaluate_on' => 'ticket'}, {'name' => 'ticket_type', 'value' => 'Incident', 'operator' => 'is', 'evaluate_on' => 'current_entity'}]}}
          end
        end
      end
    end
  end
end
