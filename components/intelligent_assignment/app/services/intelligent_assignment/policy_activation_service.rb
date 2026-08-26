# frozen_string_literal: true
module IntelligentAssignment
  class PolicyActivationService
    attr_reader :account, :active

    def initialize(args: , account: Account.current)
      @active = args[:active]
      @account = account
    end

    def call
      update_skill_based_policies_status(active: active)
    end

    private

    def update_skill_based_policies_status(active:)
      skill_based_policy_ids = collect_skill_based_policy_ids
      return if skill_based_policy_ids.empty?

      update_policies_in_batches(skill_based_policy_ids, {active: false, deactivated: !active})
    end

    def collect_skill_based_policy_ids
      policy_ids = []
      account.assignment_policies.find_each(batch_size: 100) do |policy|
        policy_ids << policy.id if skill_configured?(policy)
      end
      policy_ids
    end

    def update_policies_in_batches(policy_ids, updates)
      account.assignment_policies.update_all_in_batches(updates, { id: policy_ids })
    end

    def skill_configured?(policy)
      policy.data.with_indifferent_access['assignment_config']['skill_score'] > 0
    end
  end
end
