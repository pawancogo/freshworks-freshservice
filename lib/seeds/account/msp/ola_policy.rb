# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class OlaPolicy < Seeds::BaseFixture
        def seed
          return if current_account.cloned_account?
          seed_ola_policy
        end

        private

        def seed_ola_policy
          ticket_ola_policy = Helpdesk::OlaPolicy.seed(:account_id, :name) do |ticket|
            ticket.account_id = current_account.id
            ticket.name = 'Default OLA for Ticket Tasks'
            ticket.description = 'This is the Default OLA policy for Ticket Tasks'
            ticket.is_default = true
            ticket.active = true
            ticket.escalations = {}
            ticket.policy_type = BaseLevelAgreement::POLICY_TYPE_OLA
            ticket.parent_entity = ::OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['ticket']
            ticket.workspace_id = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          end
          Helpdesk::OlaDetail.seed_many(:sla_policy_id, [
            {
              name: 'Default OLA detail for Ticket Tasks',
              sla_policy_id: ticket_ola_policy.id,
              resolution_time: ::OlaPolicy::Constants::OLA_RESOLUTION_DEFAULT_TIME_IN_SECONDS,
              override_bhrs: false,
              account_id: current_account.id,
              resolution_time_unit: ::OlaPolicy::Constants::OLA_RESOLUTION_DEFAULT_TIME_UNIT_FOR_HOUR
            }
          ])
        end
      end
    end
  end
end
