# frozen_string_literal: true

module Seeds
  module Workspace
    module Itsm
      class SupervisorRules < Seeds::BaseFixture
        def seed
          account = current_account
          return if current_workspace&.cloned_workspace?
          workspace_id = Current.workspace_creation_seeding[:workspace_id]
          state = Current.workspace_creation_seeding[:state]
          VaRule.seed(:account_id, :name, :rule_type, :workspace_id) do |s|
            s.account_id = account.id
            s.rule_type = Va::Config::SUPERVISOR_RULE
            s.name = 'Automatically close resolved tickets after 48 hours'
            s.match_type = 'all'
            s.filter_data = [
              { name: 'status', operator: 'is', value: ::Ticket::TicketField::TicketStatus::RESOLVED },
              { name: 'resolved_at', operator: 'greater_than', value: 48 } ]
            s.action_data = [
              { name: 'status', value: ::Ticket::TicketField::TicketStatus::CLOSED } ]
            s.active = (state == ::Workspace::WORKSPACE_STATE[:active]) ? true : false
            s.position = 1
            s.description = 'This rule will close all the resolved tickets after 48 hours.'
            s.workspace_id = workspace_id
          end
        end
      end
    end
  end
end
