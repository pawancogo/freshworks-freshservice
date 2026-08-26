# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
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
            ticket.workspace_id = ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          end
          problem_ola_policy = Helpdesk::OlaPolicy.seed(:account_id, :name) do |problem|
            problem.account_id = current_account.id
            problem.name = 'Default OLA for Problem Tasks'
            problem.description = 'This is the Default OLA policy for Problem Tasks'
            problem.is_default = true
            problem.active = true
            problem.escalations = {}
            problem.policy_type = BaseLevelAgreement::POLICY_TYPE_OLA
            problem.parent_entity = ::OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['problem']
            problem.workspace_id = ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          end
          change_ola_policy = Helpdesk::OlaPolicy.seed(:account_id, :name) do |change|
            change.account_id = current_account.id
            change.name = 'Default OLA for Change Tasks'
            change.description = 'This is the Default OLA policy for Change Tasks'
            change.is_default = true
            change.active = true
            change.escalations = {}
            change.policy_type = BaseLevelAgreement::POLICY_TYPE_OLA
            change.parent_entity = ::OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['change']
            change.workspace_id = ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          end
          release_ola_policy = Helpdesk::OlaPolicy.seed(:account_id, :name) do |release|
            release.account_id = current_account.id
            release.name = 'Default OLA for Release Tasks'
            release.description = 'This is the Default OLA policy for Release Tasks'
            release.is_default = true
            release.active = true
            release.escalations = {}
            release.policy_type = BaseLevelAgreement::POLICY_TYPE_OLA
            release.parent_entity = ::OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['release']
            release.workspace_id = ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          end
          Helpdesk::OlaDetail.seed_many(:sla_policy_id, [
            {
              name: 'Default OLA detail for Ticket Tasks',
              sla_policy_id: ticket_ola_policy.id,
              resolution_time: ::OlaPolicy::Constants::OLA_RESOLUTION_DEFAULT_TIME_IN_SECONDS,
              override_bhrs: false,
              account_id: current_account.id,
              resolution_time_unit: ::OlaPolicy::Constants::OLA_RESOLUTION_DEFAULT_TIME_UNIT_FOR_HOUR
            },
            {
              name: 'Default OLA detail for Problem Tasks',
              sla_policy_id: problem_ola_policy.id,
              resolution_time: ::OlaPolicy::Constants::OLA_RESOLUTION_DEFAULT_TIME_IN_SECONDS,
              override_bhrs: false,
              account_id: current_account.id,
              resolution_time_unit: ::OlaPolicy::Constants::OLA_RESOLUTION_DEFAULT_TIME_UNIT_FOR_HOUR
            },
            {
              name: 'Default OLA detail for Change Tasks',
              sla_policy_id: change_ola_policy.id,
              resolution_time: ::OlaPolicy::Constants::OLA_RESOLUTION_DEFAULT_TIME_IN_SECONDS,
              override_bhrs: false,
              account_id: current_account.id,
              resolution_time_unit: ::OlaPolicy::Constants::OLA_RESOLUTION_DEFAULT_TIME_UNIT_FOR_HOUR
            },
            {
              name: 'Default OLA detail for Release Tasks',
              sla_policy_id: release_ola_policy.id,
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
