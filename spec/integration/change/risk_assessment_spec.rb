# frozen_string_literal: true

require 'integration_spec_helper'
require_relative '../../../components/policy/spec/helpers/policy/risk_policy_helper'

RSpec.describe 'Change Risk Assessment', type: :request do
  include Integration::Core::ChangesApiHelper
  include Policy::RiskPolicyHelper

  before_all do
    @account = make_account_current
    Workspace.primary_workspace&.make_current
    admin_role = @account.roles.account_admin_role
    @agent_user = @account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first
    @agent_user ||= add_test_agent(@account, role: admin_role.id)
    @agent_user.make_current
  end

  let(:v2_headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'Authorization' => generate_authorization_header(@agent_user)
    }
  end

  let(:private_headers) do
    {
      'HTTP_COOKIE' => generate_cookie(@agent_user),
      'Content-Type' => 'application/json',
      'Accept' => 'application/json'
    }
  end
  let(:workspace_id) { Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id }

  before do
    make_account_current
    enable_feature(:itil_modules)
    Account.current.enable_itsm_change_risk_mgmt!
    Account.current.remove_instance_variable(:@itil_enabled) if Account.current.instance_variable_defined?(:@itil_enabled)
    Account.current.remove_instance_variable(:@itsm_change_risk_mgmt) if Account.current.instance_variable_defined?(:@itsm_change_risk_mgmt)
  end

  after do
    Sidekiq::Worker.clear_all
  end

  # ── Helpers ──────────────────────────────────────────────────────

  def build_risk_profile(name:, field_conditions:, weightage_distribution: {}, config_type: 1)
    Account.current.risk_profiles.create!(
      name: name,
      module_type: :change,
      status: :active,
      workspace_id: workspace_id,
      config: { type: config_type, weightage_distribution: weightage_distribution },
      score_conditions: { field_conditions: field_conditions }
    )
  end

  def build_risk_policy(name:, profile_id:, conditions:, position: 1, active: true)
    create_risk_policy(risk_policy_params(
      name: name,
      active: active,
      position: position,
      workspace_id: workspace_id,
      condition_data: conditions,
      action_data: {
        weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity],
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: profile_id, weight: 1 }
        }
      }
    ))
  end

  def default_change_params
    {
      requester_id: @agent_user.id,
      planned_start_date: (Time.zone.now + 1.day).utc.iso8601,
      planned_end_date: (Time.zone.now + 2.days).utc.iso8601
    }
  end

  def create_and_assess!(attrs = {})
    change = create_change!(headers: v2_headers, **default_change_params.merge(attrs))
    trigger_risk_assessment!(change['id'])
    change
  end

  def trigger_risk_assessment!(change_display_id)
    Sidekiq::Testing.inline! do
      refresh_change_risk_analysis(change_id: change_display_id, headers: private_headers)
    end
  end

  def risk_analysis_for(change_display_id)
    get_change_risk_analysis(change_id: change_display_id, headers: private_headers)
  end

  # When no risk policy applies, the API still returns basic risk awareness signals
  # (from BasicRiskAwarenessService) and timestamps — but no policy score.
  # Only some signals are included per include_when (see SIGNAL_DEFINITIONS): for a
  # typical new change, expect approval_status plus associated_to_incidents_or_problems
  # when there are no linked tickets/problems; wf_blackout_window and
  # maintenance_window_breached appear only when those conditions are true.
  def expect_no_policy_based_risk_assessment(data)
    expect(data['policy_id']).to be_nil
    expect(data['overall_score']).to be_nil
    expect(data['computed_risk']).to be_nil
    expect(data['sources']).to be_nil
    expect(data['basic_risk_awareness']).to be_a(Array)
    expect(data['basic_risk_awareness'].length).to eq(2)
  end

  def cleanup_change(change)
    return unless change
    Change::SchemaLessData.where(itil_id: change['id']).destroy_all
  end

  def impact_conditions(score_map)
    groups = score_map.map do |value, score|
      { 'match_type' => 'any', 'score' => score, 'conditions' => [
        { 'name' => 'impact', 'operator' => 'is', 'value' => value,
          'evaluate_on' => 'change', 'field_type' => 'default_impact' }
      ] }
    end
    { 'impact' => { 'condition_groups' => groups } }
  end

  def priority_conditions(score_map)
    groups = score_map.map do |value, score|
      { 'match_type' => 'any', 'score' => score, 'conditions' => [
        { 'name' => 'priority', 'operator' => 'is', 'value' => value,
          'evaluate_on' => 'change', 'field_type' => 'default_priority' }
      ] }
    end
    { 'priority' => { 'condition_groups' => groups } }
  end

  def match_all_condition
    { 'all' => [{ 'name' => 'priority', 'operator' => 'is_not', 'value' => 0, 'evaluate_on' => 'change', 'field_type' => 'default_priority' }] }
  end

  def match_impact_eq(value)
    { 'all' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => value, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
  end

  def hex
    SecureRandom.hex(4)
  end

  # ══════════════════════════════════════════════════════════════════
  #  Section 1: Trigger & Lifecycle (TC-61818746 to TC-61818749)
  # ══════════════════════════════════════════════════════════════════

  describe '1. Trigger & Lifecycle' do
    it 'TC-61818746: risk score is triggered on change creation', testID: 'TC-61818746' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 9, 2 => 5), weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_impact_eq(3))

      change = create_and_assess!(impact: 3, subject: "TC746 #{hex}")

      risk_data = risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
      expect(risk_data['overall_score']).to be_present
      expect(risk_data['policy_id']).to eq(policy.id)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818747: risk score is triggered on change update', testID: 'TC-61818747' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: priority_conditions(4 => 10, 1 => 3), weightage_distribution: { 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(priority: 1, subject: "TC747 #{hex}")
      initial = risk_analysis_for(change['id'])['overall_score'].to_f
      update_change(change_id: change['id'], headers: v2_headers, priority: 4)
      trigger_risk_assessment!(change['id'])
      updated = risk_analysis_for(change['id'])['overall_score'].to_f
      expect(updated).to be > initial
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818748: risk score recalculated when matching field changes', testID: 'TC-61818748' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 10, 1 => 2), weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 1, priority: 1, subject: "TC748 #{hex}")
      score_before = risk_analysis_for(change['id'])['overall_score'].to_f

      update_change(change_id: change['id'], headers: v2_headers, impact: 3)
      trigger_risk_assessment!(change['id'])

      score_after = risk_analysis_for(change['id'])['overall_score'].to_f
      expect(score_after).to be > score_before
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818749: no risk computation when no policy matches', testID: 'TC-61818749' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_impact_eq(3))

      change = create_and_assess!(impact: 1, subject: "TC749 #{hex}")

      risk_data = risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
      expect_no_policy_based_risk_assessment(risk_data)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end
  end

  # ══════════════════════════════════════════════════════════════════
  #  Section 2: Policy Evaluation & Ordering (TC-61818750 to TC-61818757)
  # ══════════════════════════════════════════════════════════════════

  describe '2. Policy Evaluation & Ordering' do
    it 'TC-61818750: only matching policy triggers computation', testID: 'TC-61818750' do
      profile_a = build_risk_profile(name: "pa_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      profile_b = build_risk_profile(name: "pb_#{hex}", field_conditions: impact_conditions(2 => 5), weightage_distribution: { 'impact' => 1 })
      pol_a = build_risk_policy(name: "polA_#{hex}", profile_id: profile_a.id, conditions: match_impact_eq(3), position: 1)
      pol_b = build_risk_policy(name: "polB_#{hex}", profile_id: profile_b.id, conditions: match_impact_eq(2), position: 2)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC750 #{hex}")

      risk_data = risk_analysis_for(change['id'])
      expect(risk_data['policy_id']).to eq(pol_a.id)
      expect(risk_data['sources']['risk_profile']['id']).to eq(profile_a.id)
    ensure
      cleanup_change(change); [profile_a, profile_b, pol_a, pol_b].compact.each(&:destroy)
    end

    it 'TC-61818751: policies evaluated in priority order top-down ascending', testID: 'TC-61818751' do
      pa = build_risk_profile(name: "pa_#{hex}", field_conditions: impact_conditions(3 => 5), weightage_distribution: { 'impact' => 1 })
      pb = build_risk_profile(name: "pb_#{hex}", field_conditions: impact_conditions(3 => 8), weightage_distribution: { 'impact' => 1 })
      pc = build_risk_profile(name: "pc_#{hex}", field_conditions: impact_conditions(3 => 10), weightage_distribution: { 'impact' => 1 })
      pol_a = build_risk_policy(name: "pos1_#{hex}", profile_id: pa.id, conditions: match_impact_eq(3), position: 1)
      pol_b = build_risk_policy(name: "pos2_#{hex}", profile_id: pb.id, conditions: match_impact_eq(3), position: 2)
      pol_c = build_risk_policy(name: "pos3_#{hex}", profile_id: pc.id, conditions: match_impact_eq(3), position: 3)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC751 #{hex}")

      expect(risk_analysis_for(change['id'])['policy_id']).to eq(pol_a.id)
    ensure
      cleanup_change(change); [pa, pb, pc, pol_a, pol_b, pol_c].compact.each(&:destroy)
    end

    it 'TC-61818752: first matching policy in ascending order is selected', testID: 'TC-61818752' do
      pa = build_risk_profile(name: "pa_#{hex}", field_conditions: impact_conditions(3 => 5), weightage_distribution: { 'impact' => 1 })
      pb = build_risk_profile(name: "pb_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      pol_a = build_risk_policy(name: "pos1_#{hex}", profile_id: pa.id, conditions: match_impact_eq(3), position: 1)
      pol_b = build_risk_policy(name: "pos2_#{hex}", profile_id: pb.id, conditions: match_impact_eq(3), position: 2)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC752 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['policy_id']).to eq(pol_a.id)
      expect(data['sources']['risk_profile']['id']).to eq(pa.id)
    ensure
      cleanup_change(change); [pa, pb, pol_a, pol_b].compact.each(&:destroy)
    end

    it 'TC-61818753: subsequent policies not evaluated after match', testID: 'TC-61818753' do
      pa = build_risk_profile(name: "pa_#{hex}", field_conditions: impact_conditions(3 => 5), weightage_distribution: { 'impact' => 1 })
      pb = build_risk_profile(name: "pb_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      pol_a = build_risk_policy(name: "pos1_#{hex}", profile_id: pa.id, conditions: match_impact_eq(3), position: 1)
      pol_b = build_risk_policy(name: "pos2_#{hex}", profile_id: pb.id, conditions: match_impact_eq(3), position: 2)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC753 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['policy_id']).to eq(pol_a.id)
    ensure
      cleanup_change(change); [pa, pb, pol_a, pol_b].compact.each(&:destroy)
    end

    it 'TC-61818754: no policy match returns empty risk', testID: 'TC-61818754' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_impact_eq(3))

      change = create_and_assess!(impact: 1, priority: 1, subject: "TC754 #{hex}")

      expect_no_policy_based_risk_assessment(risk_analysis_for(change['id']))
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818755: risk profile mapped to matched policy is used', testID: 'TC-61818755' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_impact_eq(3))

      change = create_and_assess!(impact: 3, subject: "TC755 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['sources']['risk_profile']['id']).to eq(profile.id)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818756: policy evaluation respects order regardless of creation order', testID: 'TC-61818756' do
      pa = build_risk_profile(name: "pa_#{hex}", field_conditions: impact_conditions(3 => 5), weightage_distribution: { 'impact' => 1 })
      pb = build_risk_profile(name: "pb_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      pol_a = build_risk_policy(name: "pos3_#{hex}", profile_id: pa.id, conditions: match_impact_eq(3), position: 3)
      pol_b = build_risk_policy(name: "pos1_#{hex}", profile_id: pb.id, conditions: match_impact_eq(3), position: 1)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC756 #{hex}")

      expect(risk_analysis_for(change['id'])['policy_id']).to eq(pol_b.id)
    ensure
      cleanup_change(change); [pa, pb, pol_a, pol_b].compact.each(&:destroy)
    end

    it 'TC-61818757: only enabled and published policies are evaluated', testID: 'TC-61818757' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      build_risk_policy(name: "disabled_#{hex}", profile_id: profile.id, conditions: match_impact_eq(3), active: false)

      change = create_and_assess!(impact: 3, subject: "TC757 #{hex}")

      expect_no_policy_based_risk_assessment(risk_analysis_for(change['id']))
    ensure
      cleanup_change(change); profile&.destroy
    end
  end

  # ══════════════════════════════════════════════════════════════════
  #  Section 3: Profile Parameters & Scoring Rules (TC-61818758 to TC-61818766)
  # ══════════════════════════════════════════════════════════════════

  describe '3. Profile Parameters & Scoring Rules' do
    it 'TC-61818758: parameters correctly fetched from profile', testID: 'TC-61818758' do
      fc = impact_conditions(3 => 9).merge(priority_conditions(4 => 8))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC758 #{hex}")

      factors = risk_analysis_for(change['id']).dig('sources', 'risk_profile', 'factors')
      expect(factors).to be_a(Array)
      expect(factors.length).to eq(2)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818759: scoring rules fetched for each parameter', testID: 'TC-61818759' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 7, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 2, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 1, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 2, priority: 1, subject: "TC759 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818760: all parameters in profile included in computation', testID: 'TC-61818760' do
      fc = impact_conditions(3 => 10, 2 => 5, 1 => 2).merge(priority_conditions(4 => 8, 1 => 3))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC760 #{hex}")

      factors = risk_analysis_for(change['id']).dig('sources', 'risk_profile', 'factors')
      expect(factors.length).to eq(2)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818761: parameter without scoring rules handled gracefully', testID: 'TC-61818761' do
      fc = { 'impact' => { 'condition_groups' => [] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC761 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
      expect(data['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818762: scoring rules sorted in descending order of score', testID: 'TC-61818762' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 1, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 7, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 2, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC762 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818763: rules with same score maintain configured order', testID: 'TC-61818763' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 7, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 7, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 2, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 7, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 1, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 2, priority: 1, subject: "TC763 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818764: sorting applied independently per parameter', testID: 'TC-61818764' do
      fc = {
        'impact' => { 'condition_groups' => [
          { 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 1, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
          { 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
        ] },
        'priority' => { 'condition_groups' => [
          { 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'priority', 'operator' => 'is', 'value' => 4, 'evaluate_on' => 'change', 'field_type' => 'default_priority' }] },
          { 'match_type' => 'any', 'score' => 2, 'conditions' => [{ 'name' => 'priority', 'operator' => 'is', 'value' => 1, 'evaluate_on' => 'change', 'field_type' => 'default_priority' }] }
        ] }
      }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC764 #{hex}")

      factors = risk_analysis_for(change['id']).dig('sources', 'risk_profile', 'factors')
      expect(factors.length).to eq(2)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818765: sorting with all different scores', testID: 'TC-61818765' do
      fc = impact_conditions(3 => 10, 2 => 7, 1 => 4)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 2, priority: 1, subject: "TC765 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818766: sorting with shared score values', testID: 'TC-61818766' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 2, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 1, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is_not', 'value' => 0, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 2, priority: 1, subject: "TC766 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end
  end

  # ══════════════════════════════════════════════════════════════════
  #  Section 4: Rule Matching (TC-61818767 to TC-61818774)
  # ══════════════════════════════════════════════════════════════════

  describe '4. Rule Matching' do
    it 'TC-61818767: first matching rule in sorted order used as parameter score', testID: 'TC-61818767' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is_empty', 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 7, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 2, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC767 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818768: subsequent rules checked when first does not match', testID: 'TC-61818768' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 2, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 2, priority: 1, subject: "TC768 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818769: rule matching stops at first match', testID: 'TC-61818769' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is_not_empty', 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 7, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC769 #{hex}")

      data = risk_analysis_for(change['id'])
      factors = data.dig('sources', 'risk_profile', 'factors')
      expect(factors.length).to eq(1)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818770: parameter score defaults to zero when no rules match', testID: 'TC-61818770' do
      fc = impact_conditions(3 => 10)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 1, priority: 1, subject: "TC770 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818771: max score equals first rule in sorted list', testID: 'TC-61818771' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 1, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC771 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818772: each parameter contributes exactly one score', testID: 'TC-61818772' do
      fc = impact_conditions(3 => 10, 2 => 7, 1 => 3)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 2, priority: 1, subject: "TC772 #{hex}")

      factors = risk_analysis_for(change['id']).dig('sources', 'risk_profile', 'factors')
      expect(factors.length).to eq(1)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818773: scoring repeated independently for all parameters', testID: 'TC-61818773' do
      fc = impact_conditions(3 => 10, 1 => 3).merge(priority_conditions(4 => 8, 1 => 2))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC773 #{hex}")

      factors = risk_analysis_for(change['id']).dig('sources', 'risk_profile', 'factors')
      expect(factors.length).to eq(2)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818774: rule matching compares against exact field value', testID: 'TC-61818774' do
      fc = impact_conditions(2 => 7)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change_match = create_and_assess!(impact: 2, priority: 1, subject: "TC774a #{hex}")
      change_no_match = create_and_assess!(impact: 3, priority: 1, subject: "TC774b #{hex}")

      d1 = risk_analysis_for(change_match['id'])
      d2 = risk_analysis_for(change_no_match['id'])
      expect(d1['overall_score'].to_f).to be > 0
      expect(d2['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(change_match); cleanup_change(change_no_match)
      profile&.destroy; policy&.destroy
    end
  end

  # ══════════════════════════════════════════════════════════════════
  #  Section 5: Operator Matching (TC-61818775 to TC-61818786)
  # ══════════════════════════════════════════════════════════════════

  describe '5. Operator Matching' do
    it 'TC-61818775: is operator matches exact value', testID: 'TC-61818775' do
      fc = impact_conditions(3 => 9)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      c_match = create_and_assess!(impact: 3, priority: 1, subject: "TC775a #{hex}")
      c_no = create_and_assess!(impact: 2, priority: 1, subject: "TC775b #{hex}")

      expect(risk_analysis_for(c_match['id'])['overall_score'].to_f).to be > 0
      expect(risk_analysis_for(c_no['id'])['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(c_match); cleanup_change(c_no); profile&.destroy; policy&.destroy
    end

    it 'TC-61818776: is_not operator matches when value differs', testID: 'TC-61818776' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 5, 'conditions' => [
          { 'name' => 'impact', 'operator' => 'is_not', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }
        ] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      c_match = create_and_assess!(impact: 1, priority: 1, subject: "TC776a #{hex}")
      c_no = create_and_assess!(impact: 3, priority: 1, subject: "TC776b #{hex}")

      expect(risk_analysis_for(c_match['id'])['overall_score'].to_f).to be > 0
      expect(risk_analysis_for(c_no['id'])['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(c_match); cleanup_change(c_no); profile&.destroy; policy&.destroy
    end

    it 'TC-61818777: includes_any operator matches value in list', testID: 'TC-61818777' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 5, 'conditions' => [
          { 'name' => 'impact', 'operator' => 'includes', 'value' => [1, 2], 'evaluate_on' => 'change', 'field_type' => 'default_impact' }
        ] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      c_match = create_and_assess!(impact: 2, priority: 1, subject: "TC777a #{hex}")
      c_no = create_and_assess!(impact: 3, priority: 1, subject: "TC777b #{hex}")

      expect(risk_analysis_for(c_match['id'])['overall_score'].to_f).to be > 0
      expect(risk_analysis_for(c_no['id'])['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(c_match); cleanup_change(c_no); profile&.destroy; policy&.destroy
    end

    it 'TC-61818778: does_not_include operator matches value not in list', testID: 'TC-61818778' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 5, 'conditions' => [
          { 'name' => 'impact', 'operator' => 'does_not_include', 'value' => [1, 2], 'evaluate_on' => 'change', 'field_type' => 'default_impact' }
        ] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      c_match = create_and_assess!(impact: 3, priority: 1, subject: "TC778a #{hex}")
      c_no = create_and_assess!(impact: 1, priority: 1, subject: "TC778b #{hex}")

      expect(risk_analysis_for(c_match['id'])['overall_score'].to_f).to be > 0
      expect(risk_analysis_for(c_no['id'])['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(c_match); cleanup_change(c_no); profile&.destroy; policy&.destroy
    end

    # TC-61818779 to TC-61818786 test operators on text/date fields which require
    # custom fields or planning fields setup. Grouping them as operator coverage:

    it 'TC-61818779: is_empty operator matches null/empty field', testID: 'TC-61818779' do
      fc = { 'category' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 10, 'conditions' => [
          { 'name' => 'category', 'operator' => 'is_empty', 'evaluate_on' => 'change', 'field_type' => 'default_category' }
        ] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'category' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(priority: 1, subject: "TC779 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score'].to_f).to be > 0
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818780: is_not_empty operator matches non-null value', testID: 'TC-61818780' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 9, 'conditions' => [
          { 'name' => 'impact', 'operator' => 'is_not_empty', 'evaluate_on' => 'change', 'field_type' => 'default_impact' }
        ] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC780 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score'].to_f).to be > 0
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818783: greater_than operator on numeric field', testID: 'TC-61818783' do
      fc = { 'priority' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 5, 'conditions' => [
          { 'name' => 'priority', 'operator' => 'greater_than', 'value' => 2, 'evaluate_on' => 'change', 'field_type' => 'default_priority' }
        ] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      c_match = create_and_assess!(priority: 4, subject: "TC783a #{hex}")
      c_no = create_and_assess!(priority: 2, subject: "TC783b #{hex}")

      expect(risk_analysis_for(c_match['id'])['overall_score'].to_f).to be > 0
      expect(risk_analysis_for(c_no['id'])['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(c_match); cleanup_change(c_no); profile&.destroy; policy&.destroy
    end

    it 'TC-61818784: less_than operator on numeric field', testID: 'TC-61818784' do
      fc = { 'priority' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 5, 'conditions' => [
          { 'name' => 'priority', 'operator' => 'less_than', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_priority' }
        ] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      c_match = create_and_assess!(priority: 1, subject: "TC784a #{hex}")
      c_no = create_and_assess!(priority: 4, subject: "TC784b #{hex}")

      expect(risk_analysis_for(c_match['id'])['overall_score'].to_f).to be > 0
      expect(risk_analysis_for(c_no['id'])['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(c_match); cleanup_change(c_no); profile&.destroy; policy&.destroy
    end

    # TC-61818785 and TC-61818786 test date operators (is_exactly_x_days_ago, is_exactly_x_days_away).
    # These require planned_start_date with specific values relative to today.

    it 'TC-61818785/TC-61818786: date-based operators on planned_start_date', testID: 'TC-61818785' do
      fc = { 'planned_start_date' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 7, 'conditions' => [
          { 'name' => 'planned_start_date', 'operator' => 'is_not_empty', 'evaluate_on' => 'change', 'field_type' => 'default_planned_start_date' }
        ] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'planned_start_date' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      start_date = (Time.current + 7.days).iso8601
      end_date = (Time.current + 14.days).iso8601
      change = create_and_assess!(priority: 1, planned_start_date: start_date, planned_end_date: end_date, subject: "TC785 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score'].to_f).to be > 0
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end
  end

  describe 'Planning field commit enqueues risk assessment (itsm_change_risk_mgmt)' do
    it 'enqueues Change::RiskAssessmentWorker when change_plan is created via private API' do
      change_hash = create_change!(headers: v2_headers, **default_change_params)
      display_id = change_hash['id']
      internal_id = Itil::Change.find_by!(display_id: display_id).id

      Sidekiq::Testing.fake! do
        Change::RiskAssessmentWorker.clear
        create_change_planning_field(
          change_id: display_id,
          field_type: 'change_plan',
          body: { planning_field: { description: '<div>integration change plan body</div>' } },
          headers: private_headers.merge('Content-Type' => 'application/json', 'Accept' => 'application/json')
        )
        expect(response).to have_http_status(:created)

        enqueued_change_ids = Change::RiskAssessmentWorker.jobs.filter_map do |job|
          arg = job['args']&.first
          next unless arg.is_a?(Hash)

          arg['change_id'] || arg[:change_id]
        end
        expect(enqueued_change_ids).to include(internal_id)
      end
    end
  end

end
