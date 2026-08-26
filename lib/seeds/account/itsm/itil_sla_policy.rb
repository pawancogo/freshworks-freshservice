# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
      class ItilSlaPolicy < Seeds::BaseFixture
        def seed
          return if current_account.cloned_account?
          seed_sla_policy
        end

        private

        def seed_sla_policy
          change_policy = Helpdesk::SlaPolicy.seed(:account_id, :name) do |s|
            s.account_id = current_account.id
            s.name = 'Default SLA Policy - Changes'
            s.description = 'default policy'
            s.is_default = true
            s.escalations = {}
            s.policy_type = BaseLevelAgreement::POLICY_TYPE_SLA
            s.parent_entity = :change
          end

          problem_policy = Helpdesk::SlaPolicy.seed(:account_id, :name) do |s|
            s.account_id = current_account.id
            s.name = 'Default SLA Policy - Problems'
            s.description = 'default policy'
            s.is_default = true
            s.escalations = {}
            s.policy_type = BaseLevelAgreement::POLICY_TYPE_SLA
            s.parent_entity = :problem
          end

          [change_policy, problem_policy].each do |policy|
            Helpdesk::SlaDetail.seed_many(:sla_policy_id, :priority, [
              {
                name: 'Sla for low priority',
                priority: 1,
                sla_policy_id: policy.id,
                resolution_time: 1209600, # 2 Weeks
                override_bhrs: false,
                resolution_time_unit: 3 # days
              },

              {
                name: 'Sla for medium priority',
                priority: 2,
                sla_policy_id: policy.id,
                resolution_time: 604800, # 1 week
                override_bhrs: false,
                resolution_time_unit: 3 # days
              },

              {
                name: 'Sla for high priority',
                priority: 3,
                sla_policy_id: policy.id,
                resolution_time: 259200, # 3 days
                override_bhrs: false,
                resolution_time_unit: 2 # hours
              },

              {
                name: 'Sla for urgent priority',
                priority: 4,
                sla_policy_id: policy.id,
                resolution_time: 86400, # 24 hours
                override_bhrs: false,
                resolution_time_unit: 2 # hours
              }
            ])
          end
        end
      end
    end
  end
end
