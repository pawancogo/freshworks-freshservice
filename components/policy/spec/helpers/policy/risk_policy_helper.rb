# frozen_string_literal: true

module Policy
  module RiskPolicyHelper
    def create_risk_policy(params = {})
      detail_attrs = params.extract!(:condition_data, :action_data)
      policy = FactoryBot.build(:risk_policy, params)
      policy.save(validate: false)
      detail = policy.policy_detail || policy.create_policy_detail(account_id: policy.account_id)
      detail.update(detail_attrs.compact) if detail_attrs.values.any?(&:present?)
      policy
    end

    KNOWN_PARAM_KEYS = %i[name description module_type active is_default condition_data action_data workspace_id].freeze

    def risk_policy_params(params = {})
      defaults = {
        name: params[:name] || Faker::Lorem.characters(number: 10),
        description: params[:description] || Faker::Lorem.sentence,
        module_type: params[:module_type] || 'change',
        active: params.fetch(:active, true),
        is_default: params.fetch(:is_default, false),
        condition_data: params[:condition_data] || { all: [{ name: 'priority', value: '4', operator: 'is' }] },
        action_data: params[:action_data] || {
          weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:weightage_distribution],
          risk_assessment_sources: {
            risk_profile: { enabled: true, id: 1, weight: 70 },
            survey: { enabled: true, id: 1, weight: 30 }
          }
        },
        workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      }
      defaults.merge(params.except(*KNOWN_PARAM_KEYS))
    end

    def draft_risk_policy_params(params = {})
      risk_policy_params(params).merge(save_as_draft: 'true')
    end

    def delegator_options(overrides = {})
      {
        scoper: overrides[:scoper] || double_scoper,
        action: overrides[:action] || :create,
        module_type: overrides[:module_type] || :change,
        policy_type: overrides[:policy_type] || :risk_policy,
        max_policies: overrides[:max_policies] || 100,
        params: overrides[:params] || {},
        workspace: overrides[:workspace]
      }
    end

    def double_scoper
      scoper = double('Scoper')
      allow(scoper).to receive_messages(not_deleted: scoper, standalone: scoper, where: scoper, not: scoper,
                                        count: 0, exists?: false, find_by: nil)
      scoper
    end
  end
end
