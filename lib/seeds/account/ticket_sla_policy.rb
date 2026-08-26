# frozen_string_literal: true
module Seeds
  module Account
      class TicketSlaPolicy < Seeds::BaseFixture
        include Seeds::Helper::SlaPolicy
        def seed
          return if current_account.cloned_account?
          seed_sla_policy
        end

        private

        def seed_sla_policy
          workspace_id = WorkspaceStrategies::Helpers::SlaPolicy.fetch(:default_workspace_id)
          ticket_policy = Helpdesk::SlaPolicy.create!(
            account_id: current_account.id,
            name: 'Default SLA Policy',
            description: 'default policy',
            is_default: true,
            escalations: {},
            api_name: Helpdesk::SlaPolicy.api_name_formator('Default SLA Policy'),
            workspace_id: workspace_id,
            policy_type: BaseLevelAgreement::POLICY_TYPE_SLA
          )
          seed_ticket_sla_detail(ticket_policy)
        end
      end
    end
end
