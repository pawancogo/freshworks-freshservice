# frozen_string_literal: true

module Policy
  module Contracts
    module Change
      class RiskPolicyContract < ::Policy::Contracts::BaseContract
        MAX_POLICIES_PER_WORKSPACE = 100
        RISK_POLICY_PARAMS = %i[risk_profile_id survey_id save_as_draft published_policy_id].freeze

        def module_type
          :change
        end

        def policy_type
          :risk_policy
        end

        def max_policies
          MAX_POLICIES_PER_WORKSPACE
        end

        def scoper(workspace)
          workspace.change_risk_policies
        end

        def permitted_params
          base_permitted_params + RISK_POLICY_PARAMS
        end

        def policy_model_class
          ::Policy::Change::RiskPolicy
        end

        def validator_for(params)
          ::Policy::Policies::Change::RiskPolicy::Validation.new(
            params.except(*CONTROL_PARAMS)
          )
        end

        def delegator_for(policy, action:, workspace:, params: {})
          ::Policy::Change::RiskPolicyDelegator.new(policy, {
            scoper: scoper(workspace),
            workspace: workspace,
            action: action,
            module_type: module_type,
            policy_type: policy_type,
            max_policies: max_policies,
            params: params
          })
        end

        def blueprint
          ::Policy::Change::RiskPolicyBlueprint
        end

        def apply_filters(scope, params)
          scope = super
          if params[:risk_profile_id].present? || params[:profile_id].present?
            profile_id = params[:risk_profile_id] || params[:profile_id]
            scope = scope.joins(:policy_detail)
                         .where("JSON_EXTRACT(policy_details.action_data, '$.risk_profile_id') = ?", profile_id.to_i)
          end

          if params[:survey_id].present?
            scope = scope.joins(:policy_detail).select do |policy|
              policy.survey_id == params[:survey_id].to_s
            end
          end
          scope
        end

        def hard_delete?
          true
        end

        def pre_actions(action_name)
          case action_name
          when :create, :update, :destroy
            [::ContractActions::Change::SurveyRiskPolicyPreAction.new]
          else
            []
          end
        end

        def post_actions(action_name)
          case action_name
          when :create, :update, :destroy
            [::ContractActions::Change::SurveyRiskPolicyPostAction.new]
          else
            []
          end
        end

        def required_feature_flag
          :itsm_change_risk_mgmt
        end

        private

        def assign_type_specific_attributes(policy, params)
          detail = policy.policy_detail || policy.build_policy_detail(account_id: Account.current.id)

          current_action_data = detail.action_data.presence || {}
          detail.action_data = current_action_data

          policy.published_policy_id = params[:published_policy_id] if params.key?(:published_policy_id)
        end
      end
    end
  end
end
