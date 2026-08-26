# frozen_string_literal: true

module Seeds
  module Workspace
    module Itsm
      class ChangeRiskPolicies < Seeds::BaseFixture
        attr_reader :workspace_id

        def initialize(workspace_id: current_workspace&.display_id)
          @workspace_id = workspace_id
        end

        def seed
          return unless current_workspace&.primary?
          return unless current_account.itsm_change_risk_mgmt?
          return if current_account.sandbox_account? || current_account.cloned_account?
          return if current_account.change_risk_policies.exists?

          standard_profile = build_risk_profile(**standard_risk_profile_attrs)
          emergency_profile = build_risk_profile(**emergency_risk_profile_attrs)

          build_risk_policy(**standard_risk_policy_attrs(standard_profile))
          build_risk_policy(**emergency_risk_policy_attrs(emergency_profile))
        end

        private

        def build_risk_profile(name:, description:, config:, score_conditions:)
          RiskProfiles::RiskProfile.seed(:account_id, :workspace_id, :module_type, :name) do |profile|
            profile.account_id = current_account.id
            profile.workspace_id = workspace_id
            profile.module_type = :change
            profile.name = name
            profile.description = description
            profile.config = config
            profile.score_conditions = score_conditions
            profile.status = :active
          end
        end

        def build_risk_policy(name:, description:, position:, condition_data:, action_data:)
          policy = Policy::Change::RiskPolicy.seed(:account_id, :workspace_id, :name, :module_type, :policy_type) do |p|
            p.account_id = current_account.id
            p.workspace_id = workspace_id
            p.module_type = ::Policy::Constants::MODULE_TYPE[:change]
            p.policy_type = ::Policy::Constants::POLICY_TYPE[:risk_policy]
            p.name = name
            p.description = description
            p.position = position
            p.active = true
            p.deleted = false
            p.status = :published
          end

          detail = policy.policy_detail || policy.create_policy_detail(account_id: current_account.id)
          detail.update!(
            condition_data: condition_data,
            action_data: action_data
          )
          policy
        end

        def standard_risk_profile_attrs
          {
            name: 'Standard Change Risk Profile',
            description: "A baseline risk assessment profile that evaluates standard changes based on planning quality, scheduling conflicts, and approvals. Use this as a starting point to understand how risk scoring works and customize it to fit your organization\u2019s needs.",
            config: standard_profile_config,
            score_conditions: standard_profile_score_conditions
          }
        end

        def standard_profile_config
          {
            type: ::RiskProfiles::Public::Constants::CONFIG_TYPE[:equal_weights],
            weightage_distribution: {
              change_reason_description: 1,
              change_impact_description: 1,
              change_plan_description: 1,
              backout_plan_description: 1,
              wf_blackout_window: 1,
              wf_maintenance_window_present: 1,
              changes_in_maintenance_window_count: 1,
              maintenance_window_breached: 1,
              approval_status: 1
            }
          }
        end

        def standard_profile_score_conditions
          {
            field_conditions: {
              change_reason_description: text_field_conditions('change_reason_description', 'default_change_reason', 10),
              change_impact_description: text_field_conditions('change_impact_description', 'default_change_impact', 5),
              change_plan_description: text_field_conditions('change_plan_description', 'default_change_plan', 10),
              backout_plan_description: text_field_conditions('backout_plan_description', 'default_backout_plan', 10),
              wf_blackout_window: checkbox_field_conditions('wf_blackout_window', true_score: 10, false_score: 0),
              wf_maintenance_window_present: checkbox_field_conditions('wf_maintenance_window_present', true_score: 0, false_score: 5),
              changes_in_maintenance_window_count: maintenance_window_count_conditions,
              maintenance_window_breached: checkbox_field_conditions('maintenance_window_breached', true_score: 8, false_score: 0),
              approval_status: approval_status_conditions
            }
          }
        end

        def emergency_risk_profile_attrs
          {
            name: 'Emergency Change Risk Profile',
            description: 'Assesses emergency change risk using key factors such as impact, rollout and backout readiness, blackout window conflicts, approval status, and assignment. Helps teams make informed decisions quickly while minimizing potential disruption. Use this as a starting point to customize emergency change risk scoring for your organization.',
            config: emergency_profile_config,
            score_conditions: emergency_profile_score_conditions
          }
        end

        def emergency_profile_config
          {
            type: ::RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights],
            weightage_distribution: {
              change_reason_description: 11,
              change_impact_description: 16,
              change_plan_description: 10,
              backout_plan_description: 15,
              wf_blackout_window: 13,
              approval_status: 15,
              group_id: 10,
              owner_id: 10
            }
          }
        end

        def emergency_profile_score_conditions
          {
            field_conditions: {
              change_reason_description: text_field_conditions('change_reason_description', 'default_change_reason', 10),
              change_impact_description: text_field_conditions('change_impact_description', 'default_change_impact', 5),
              change_plan_description: text_field_conditions('change_plan_description', 'default_change_plan', 10),
              backout_plan_description: text_field_conditions('backout_plan_description', 'default_backout_plan', 10),
              wf_blackout_window: checkbox_field_conditions('wf_blackout_window', true_score: 10, false_score: 0),
              approval_status: approval_status_conditions,
              group_id: empty_field_conditions('group_id', 'default_group', 10),
              owner_id: empty_field_conditions('owner_id', 'default_agent', 10)
            }
          }
        end

        def standard_risk_policy_attrs(profile)
          {
            name: 'Standard Change Risk Policy',
            description: 'A baseline risk policy for standard changes that combines automated evaluation of change parameters with additional insights from risk survey responses. Use this as a starting point to customize how risk is calculated in your organization.',
            position: 1,
            condition_data: standard_policy_condition_data,
            action_data: standard_policy_action_data(profile)
          }
        end

        def standard_policy_condition_data
          {
            all: [
              { name: 'change_type', operator: 'is', value: Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:standard].to_s, evaluate_on: 'change', field_type: 'default_change_type' },
              { name: 'status', operator: 'is', value: Itil::ChangeConstants::OPEN.to_s, evaluate_on: 'change', field_type: 'default_status' }
            ]
          }
        end

        def standard_policy_action_data(profile)
          {
            weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity],
            risk_assessment_sources: {
              risk_profile: { enabled: true, id: profile.id, weight: 1 },
              survey: { enabled: false, id: nil, weight: 1 }
            }
          }
        end

        def emergency_risk_policy_attrs(profile)
          {
            name: 'Emergency Change Risk Policy',
            description: 'A risk policy for emergency changes that uses predefined change parameters to assess risk based on the highest severity. Designed to support rapid decision-making for time-critical changes while ensuring appropriate risk visibility and control. Use this as a starting point to customize how risk is calculated in your organization.',
            position: 2,
            condition_data: emergency_policy_condition_data,
            action_data: emergency_policy_action_data(profile)
          }
        end

        def emergency_policy_condition_data
          {
            all: [
              { name: 'change_type', operator: 'is', value: Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:emergency].to_s, evaluate_on: 'change', field_type: 'default_change_type' },
              { name: 'status', operator: 'is', value: Itil::ChangeConstants::OPEN.to_s, evaluate_on: 'change', field_type: 'default_status' }
            ]
          }
        end

        def emergency_policy_action_data(profile)
          {
            weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity],
            risk_assessment_sources: {
              risk_profile: { enabled: true, id: profile.id, weight: 1 },
              survey: { enabled: false, id: nil, weight: 1 }
            }
          }
        end

        def text_field_conditions(field_name, field_type, empty_score)
          {
            condition_groups: [
              {
                match_type: 'any', score: 0,
                conditions: [{ name: field_name, operator: 'is_not_empty', value: nil, evaluate_on: 'change', field_type: field_type }]
              },
              {
                match_type: 'any', score: empty_score,
                conditions: [{ name: field_name, operator: 'is_empty', value: nil, evaluate_on: 'change', field_type: field_type }]
              }
            ]
          }
        end

        def checkbox_field_conditions(field_name, true_score:, false_score:)
          {
            condition_groups: [
              {
                match_type: 'any', score: true_score,
                conditions: [{ name: field_name, operator: 'is', value: true, evaluate_on: 'change', field_type: 'custom_checkbox' }]
              },
              {
                match_type: 'any', score: false_score,
                conditions: [{ name: field_name, operator: 'is', value: false, evaluate_on: 'change', field_type: 'custom_checkbox' }]
              }
            ]
          }
        end

        def empty_field_conditions(field_name, field_type, empty_score)
          {
            condition_groups: [
              {
                match_type: 'any', score: empty_score,
                conditions: [{ name: field_name, operator: 'is_empty', value: nil, evaluate_on: 'change', field_type: field_type }]
              }
            ]
          }
        end

        def maintenance_window_count_conditions
          {
            condition_groups: [
              {
                match_type: 'any', score: 5,
                conditions: [{ name: 'changes_in_maintenance_window_count', operator: 'less_than_or_eql', value: 10, evaluate_on: 'change', field_type: 'custom_number' }]
              },
              {
                match_type: 'any', score: 8,
                conditions: [{ name: 'changes_in_maintenance_window_count', operator: 'greater_than', value: 10, evaluate_on: 'change', field_type: 'custom_number' }]
              }
            ]
          }
        end

        def approval_status_conditions
          {
            condition_groups: [
              {
                match_type: 'any', score: 10,
                conditions: [{ name: 'approval_status', operator: 'includes', value: %w[2 3 4], evaluate_on: 'change', field_type: 'default_approval_status' }]
              },
              {
                match_type: 'any', score: 6,
                conditions: [{ name: 'approval_status', operator: 'is', value: '0', evaluate_on: 'change', field_type: 'default_approval_status' }]
              },
              {
                match_type: 'any', score: 0,
                conditions: [{ name: 'approval_status', operator: 'is', value: '1', evaluate_on: 'change', field_type: 'default_approval_status' }]
              }
            ]
          }
        end
      end
    end
  end
end
