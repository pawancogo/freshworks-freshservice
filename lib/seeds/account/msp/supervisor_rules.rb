# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class SupervisorRules < Seeds::BaseFixture
        def seed
          return if current_account.cloned_account?

          seed_supervisor_rules
        end

        private

        def seed_supervisor_rules
          global_workspace = current_account.workspaces_from_cache_by_display_ids[::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID].make_current
          VaRule.seed(:account_id, :name, :rule_type, :workspace_id) do |s|
            s.account_id = current_account.id
            s.rule_type = Va::Config::SUPERVISOR_RULE
            s.name = 'Automatically close resolved tickets after 48 hours'
            s.match_type = 'all'
            s.filter_data = [
              { name: 'status', operator: 'is', value: ::Ticket::TicketField::TicketStatus::RESOLVED },
              { name: 'resolved_at', operator: 'greater_than', value: 48 } ]
            s.action_data = [
              { name: 'status', value: ::Ticket::TicketField::TicketStatus::CLOSED } ]
            s.active = false
            s.position = 1
            s.description = 'This rule will close all the resolved tickets after 48 hours.'
            s.workspace_id = global_workspace.display_id
          end
        end
      end
    end
  end
end
