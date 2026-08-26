# frozen_string_literal: true
module Seeds
  module Workspace
    module Itsm
      class BusinessRules < Seeds::BaseFixture
        include ::BusinessRules::Constants

        def seed
          return if current_workspace.cloned_workspace? || !current_account.br_system_action_enabled?
          seed_business_rules
        end

        private

        def seed_business_rules
          workspace_id = Current.workspace_creation_seeding[:workspace_id]
          template_type = Current.workspace_creation_seeding[:template_type]
          @position = 0
          seed_non_it_business_rule(workspace_id) if template_type.to_sym != :it
          seed_primary_ws_business_rule(workspace_id) if workspace_id == ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          seed_service_catalog_business_rule(workspace_id) if current_account.service_catalog_enabled?
        end

        def seed_non_it_business_rule(workspace_id)
          BusinessRule.seed(:name, :workspace_id) do |s|
            s.account_id = current_account.id
            s.name = 'Hide Impact and Urgency from Ticket Form'
            s.module_type = MODULE_TYPE[:ticket]
            s.user_type = USER_TYPE[:both]
            s.form_type = FORM_TYPE[:both]
            s.rule_type = RULE_TYPE[:client_side]
            s.state = STATE[:inactive]
            s.position = -1
            s.flags = FLAGS[:is_reversible] | BR_ACTION_FLAG_MAPPING["default"]
            s.rule_data = {'action_data' => {'action' => [{'name' => %w[impact urgency], 'property' => 'hide'}]}, 'condition_data' => {'all' => nil}}
            s.workspace_id = workspace_id
          end
        end

        def seed_primary_ws_business_rule(workspace_id)
          BusinessRule.seed(:name, :workspace_id) do |s|
            s.account_id = current_account.id
            s.name = 'Mandate resolution note on resolving tickets'
            s.module_type = MODULE_TYPE[:ticket]
            s.user_type = USER_TYPE[:agent]
            s.form_type = FORM_TYPE[:edit_form]
            s.rule_type = RULE_TYPE[:both]
            s.state = STATE[:active]
            s.position = @position += 1
            s.flags = FLAGS[:is_reversible] | BR_ACTION_FLAG_MAPPING["default"]
            s.workspace_id = workspace_id
            s.rule_data = {'action_data' => {'action' => [{'name' => %w[resolution_notes_data], 'property' => 'mandate'}]}, 'condition_data' => {'all' => [{'name' => 'status', 'value' => ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES, 'operator' => 'includes', 'evaluate_on' => 'ticket'}, {'name' => 'ticket_type', 'value' => 'Incident', 'operator' => 'is', 'evaluate_on' => 'current_entity'}]}}
          end
        end

        def seed_service_catalog_business_rule(workspace_id)
          BusinessRule.seed(:name, :workspace_id) do |s|
            s.account_id = current_account.id
            s.name = I18n.t('admin.business_rules.system_approval_status_rule')
            s.module_type = MODULE_TYPE[:ticket]
            s.user_type = USER_TYPE[:agent]
            s.form_type = FORM_TYPE[:edit_form]
            s.rule_type = RULE_TYPE[:client_side]
            s.state = STATE[:inactive]
            s.position = @position += 1
            s.flags = FLAGS[:is_reversible] | BR_ACTION_FLAG_MAPPING["default"]
            s.workspace_id = workspace_id
            s.rule_data = {'action_data' => {'action' => [{'name' => EXPLICIT_BR_ACTION_VALIDATION, 'property' => 'show'}]}, 'condition_data' => {'all' => [{'name' => 'approval_status', 'value' => %w[0 1], 'operator' => 'includes', 'evaluate_on' => 'ticket'}]}}
          end
        end
      end
    end
  end
end
