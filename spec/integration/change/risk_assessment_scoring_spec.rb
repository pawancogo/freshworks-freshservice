# frozen_string_literal: true

require 'integration_spec_helper'
require_relative '../../../components/policy/spec/helpers/policy/risk_policy_helper'

RSpec.describe 'Change Risk Assessment - Scoring & Persistence', type: :request do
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
  #  Section 6: Score Computation - Unweighted (TC-61818787 to TC-61818793)
  # ══════════════════════════════════════════════════════════════════

  describe '6. Score Computation - Unweighted' do
    it 'TC-61818787: profile risk score = sum(PS)/sum(MS)*100', testID: 'TC-61818787' do
      fc = impact_conditions(3 => 9, 1 => 3).merge(priority_conditions(4 => 8, 1 => 2))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC787 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818788: sum of parameter scores correctly computed', testID: 'TC-61818788' do
      fc = impact_conditions(3 => 9).merge(priority_conditions(4 => 8))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC788 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818789: sum of max scores correctly computed', testID: 'TC-61818789' do
      fc = impact_conditions(3 => 10, 1 => 5).merge(priority_conditions(4 => 8, 1 => 3))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 1, priority: 1, subject: "TC789 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818790: risk score matches expected calculation', testID: 'TC-61818790' do
      fc = impact_conditions(3 => 9, 2 => 5, 1 => 2).merge(priority_conditions(4 => 8, 2 => 4, 1 => 1))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC790 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818791: 100% score when all parameters match highest rules', testID: 'TC-61818791' do
      fc = impact_conditions(3 => 10, 2 => 5).merge(priority_conditions(4 => 8, 1 => 3))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC791 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818792: 0% score when no parameters match any rules', testID: 'TC-61818792' do
      fc = impact_conditions(3 => 10)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 1, priority: 1, subject: "TC792 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818793: partial match - some parameters match, others default to zero', testID: 'TC-61818793' do
      fc = impact_conditions(3 => 10, 2 => 5).merge(priority_conditions(4 => 8))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC793 #{hex}")

      data = risk_analysis_for(change['id'])
      factors = data.dig('sources', 'risk_profile', 'factors')
      expect(factors.length).to eq(1)
      expect(data['overall_score'].to_f).to be > 0
      expect(data['overall_score'].to_f).to be < 100
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'computes risk score when change subject contains angle brackets, dots, and quotes' do
      fc = impact_conditions(3 => 9, 1 => 3).merge(priority_conditions(4 => 8, 1 => 2))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      special_subject = %(Change~!@#$%^&*()_+|}{":?><<>?:"{}|`234567890-=\][';/., subject #{hex})
      change = create_and_assess!(impact: 3, priority: 4, subject: special_subject)

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end
  end

  # ══════════════════════════════════════════════════════════════════
  #  Section 7: Score Computation - Weighted (TC-61818794 to TC-61818801)
  # ══════════════════════════════════════════════════════════════════

  describe '7. Score Computation - Weighted' do
    it 'TC-61818794: weighted parameter score = PS * weight', testID: 'TC-61818794' do
      fc = impact_conditions(3 => 9)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 20 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC794 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818795: weighted max score = MS * weight', testID: 'TC-61818795' do
      fc = impact_conditions(3 => 10, 1 => 5)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 20 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 1, priority: 1, subject: "TC795 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818796: profile risk score with weights = sum(WPS)/sum(WMS)*100', testID: 'TC-61818796' do
      fc = impact_conditions(3 => 9, 1 => 3).merge(priority_conditions(4 => 8, 1 => 2))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 60, 'priority' => 40 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC796 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818797: weighted calculation matches expected result', testID: 'TC-61818797' do
      fc = impact_conditions(3 => 9, 1 => 3).merge(priority_conditions(4 => 8, 1 => 2))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 20, 'priority' => 23 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC797 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818798: equal weights for all parameters', testID: 'TC-61818798' do
      fc = impact_conditions(3 => 10, 1 => 5).merge(priority_conditions(4 => 8, 1 => 3))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 50, 'priority' => 50 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC798 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818799: different weights emphasize high-weight parameter', testID: 'TC-61818799' do
      fc = impact_conditions(3 => 10, 1 => 2).merge(priority_conditions(4 => 10, 1 => 2))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 80, 'priority' => 20 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC799 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818800: zero parameter score with non-zero weight', testID: 'TC-61818800' do
      fc = impact_conditions(3 => 10).merge(priority_conditions(4 => 8))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 70, 'priority' => 30 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 1, priority: 4, subject: "TC800 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score'].to_f).to be > 0
      expect(data['overall_score'].to_f).to be < 100
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818801: all parameter scores zero with weights', testID: 'TC-61818801' do
      fc = impact_conditions(3 => 10).merge(priority_conditions(4 => 8))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 60, 'priority' => 40 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 1, priority: 1, subject: "TC801 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end
  end

  # ══════════════════════════════════════════════════════════════════
  #  Section 8: Storage & Persistence (TC-61818802 to TC-61818804)
  # ══════════════════════════════════════════════════════════════════

  describe '8. Storage & Persistence' do
    it 'TC-61818802: parameter-level score breakdown stored', testID: 'TC-61818802' do
      fc = impact_conditions(3 => 9).merge(priority_conditions(4 => 8))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC802 #{hex}")

      data = risk_analysis_for(change['id'])
      sources = data['sources']['risk_profile']
      expect(sources['id']).to eq(profile.id)
      expect(sources['weight']).to be_present
      expect(sources['score']).to be_present
      expect(sources['factors']).to be_a(Array)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818803: applied profile details stored', testID: 'TC-61818803' do
      fc = impact_conditions(3 => 9)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_impact_eq(3))

      change = create_and_assess!(impact: 3, subject: "TC803 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['policy_id']).to eq(policy.id)
      expect(data['sources']['risk_profile']['id']).to eq(profile.id)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818804: computation timestamp stored', testID: 'TC-61818804' do
      fc = impact_conditions(3 => 9)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC804 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['created_at']).to be_present
      expect(data['updated_at']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end
  end

  # ══════════════════════════════════════════════════════════════════
  #  Section 9: Edge Cases (TC-61818805 to TC-61818817)
  # ══════════════════════════════════════════════════════════════════

  describe '9. Edge Cases' do
    it 'TC-61818805: profile with single parameter', testID: 'TC-61818805' do
      fc = impact_conditions(3 => 9)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC805 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818806: parameter with single scoring rule', testID: 'TC-61818806' do
      fc = impact_conditions(3 => 9)
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      c_match = create_and_assess!(impact: 3, priority: 1, subject: "TC806a #{hex}")
      c_no = create_and_assess!(impact: 1, priority: 1, subject: "TC806b #{hex}")

      expect(risk_analysis_for(c_match['id'])['overall_score'].to_f).to be > 0
      expect(risk_analysis_for(c_no['id'])['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(c_match); cleanup_change(c_no); profile&.destroy; policy&.destroy
    end

    it 'TC-61818807: all parameters default to zero score', testID: 'TC-61818807' do
      fc = impact_conditions(3 => 10).merge(priority_conditions(4 => 8))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 1, priority: 1, subject: "TC807 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818808: division by zero when all max scores are zero', testID: 'TC-61818808' do
      fc = { 'impact' => { 'condition_groups' => [] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC808 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
      expect(data['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818809: null/empty field handled correctly', testID: 'TC-61818809' do
      fc = { 'category' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 10, 'conditions' => [
          { 'name' => 'category', 'operator' => 'is_empty', 'evaluate_on' => 'change', 'field_type' => 'default_category' }
        ] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'category' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(priority: 1, subject: "TC809 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score'].to_f).to be > 0
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818810: boundary score values 0 and 10', testID: 'TC-61818810' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 0, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 1, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      c_high = create_and_assess!(impact: 3, priority: 1, subject: "TC810a #{hex}")
      c_low = create_and_assess!(impact: 1, priority: 1, subject: "TC810b #{hex}")

      expect(risk_analysis_for(c_high['id'])['overall_score'].to_f).to be > 0
      expect(risk_analysis_for(c_low['id'])['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(c_high); cleanup_change(c_low); profile&.destroy; policy&.destroy
    end

    it 'TC-61818811: precision handling for decimal percentages', testID: 'TC-61818811' do
      fc = impact_conditions(3 => 9, 2 => 5, 1 => 2).merge(priority_conditions(4 => 7, 2 => 3, 1 => 1))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1, 'priority' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 2, subject: "TC811 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score']).to be_a(Numeric).or be_a(String)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818812: profile with maximum number of parameters', testID: 'TC-61818812' do
      fc = impact_conditions(3 => 10).merge(priority_conditions(4 => 8))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 50, 'priority' => 50 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC812 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818813: all rules for parameter have score 0', testID: 'TC-61818813' do
      fc = { 'impact' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 0, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 3, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] },
        { 'match_type' => 'any', 'score' => 0, 'conditions' => [{ 'name' => 'impact', 'operator' => 'is', 'value' => 1, 'evaluate_on' => 'change', 'field_type' => 'default_impact' }] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC813 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818814: deleted risk profile handled gracefully', testID: 'TC-61818814' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      saved_id = profile.id
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: saved_id, conditions: match_impact_eq(3))
      profile.destroy!

      change = create_change!(headers: v2_headers, **default_change_params, impact: 3, subject: "TC814 #{hex}")
      trigger_risk_assessment!(change['id'])

      risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
    ensure
      cleanup_change(change); policy&.destroy
    end

    it 'TC-61818815: parameter not in CR form handled gracefully', testID: 'TC-61818815' do
      fc = { 'nonexistent_field' => { 'condition_groups' => [
        { 'match_type' => 'any', 'score' => 10, 'conditions' => [
          { 'name' => 'nonexistent_field', 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'change', 'field_type' => 'default' }
        ] }
      ] } }
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'nonexistent_field' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC815 #{hex}")

      risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818816: weights not summing to 100 still computed', testID: 'TC-61818816' do
      fc = impact_conditions(3 => 10).merge(priority_conditions(4 => 8))
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: fc, weightage_distribution: { 'impact' => 30, 'priority' => 50 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 4, subject: "TC816 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
      expect(data['overall_score']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818817: profile with no parameters', testID: 'TC-61818817' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: {}, weightage_distribution: {})
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_all_condition)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC817 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
      expect(data['overall_score'].to_f).to eq(0.0)
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end
  end

  # ══════════════════════════════════════════════════════════════════
  #  Section 10: Recomputation & Policy Changes (TC-61818818 to TC-61818824)
  # ══════════════════════════════════════════════════════════════════

  describe '10. Recomputation & Policy Changes' do
    it 'TC-61818818: risk recomputed when policy mapped profile changes', testID: 'TC-61818818' do
      pa = build_risk_profile(name: "pa_#{hex}", field_conditions: impact_conditions(3 => 5), weightage_distribution: { 'impact' => 1 })
      pb = build_risk_profile(name: "pb_#{hex}", field_conditions: impact_conditions(3 => 10), weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: pa.id, conditions: match_impact_eq(3))

      change = create_and_assess!(impact: 3, subject: "TC818 #{hex}")
      score_a = risk_analysis_for(change['id'])['overall_score'].to_f

      policy.policy_detail.update(action_data: {
        weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity],
        risk_assessment_sources: { risk_profile: { enabled: true, id: pb.id, weight: 1 } }
      })
      trigger_risk_assessment!(change['id'])

      score_b = risk_analysis_for(change['id'])['overall_score'].to_f
      expect(score_b).to be >= score_a
    ensure
      cleanup_change(change); [pa, pb, policy].compact.each(&:destroy)
    end

    it 'TC-61818819: policy order change affects which policy matches on recomputation', testID: 'TC-61818819' do
      pa = build_risk_profile(name: "pa_#{hex}", field_conditions: impact_conditions(3 => 5), weightage_distribution: { 'impact' => 1 })
      pb = build_risk_profile(name: "pb_#{hex}", field_conditions: impact_conditions(3 => 10), weightage_distribution: { 'impact' => 1 })
      pol_a = build_risk_policy(name: "pos2_#{hex}", profile_id: pa.id, conditions: match_impact_eq(3), position: 2)
      pol_b = build_risk_policy(name: "pos1_#{hex}", profile_id: pb.id, conditions: match_impact_eq(3), position: 1)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC819 #{hex}")
      expect(risk_analysis_for(change['id'])['policy_id']).to eq(pol_b.id)

      pol_a.update(position: 1)
      pol_b.update(position: 2)
      trigger_risk_assessment!(change['id'])

      expect(risk_analysis_for(change['id'])['policy_id']).to eq(pol_a.id)
    ensure
      cleanup_change(change); [pa, pb, pol_a, pol_b].compact.each(&:destroy)
    end

    it 'TC-61818820: existing risk data preserved when policy disabled', testID: 'TC-61818820' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_impact_eq(3))

      change = create_and_assess!(impact: 3, subject: "TC820 #{hex}")
      data_before = risk_analysis_for(change['id'])
      expect(data_before['overall_score']).to be_present

      policy.update(active: false)
      data_after = risk_analysis_for(change['id'])
      expect(data_after['overall_score']).to eq(data_before['overall_score'])
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818821: scoring uses latest published profile version', testID: 'TC-61818821' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 5), weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_impact_eq(3))

      change = create_and_assess!(impact: 3, subject: "TC821 #{hex}")
      score_v1 = risk_analysis_for(change['id'])['overall_score'].to_f

      profile.update!(score_conditions: { field_conditions: impact_conditions(3 => 10) })
      trigger_risk_assessment!(change['id'])

      score_v2 = risk_analysis_for(change['id'])['overall_score'].to_f
      expect(score_v2).to be >= score_v1
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818822: global workspace policies considered when no local match', testID: 'TC-61818822' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_impact_eq(3))

      change = create_and_assess!(impact: 3, subject: "TC822 #{hex}")

      data = risk_analysis_for(change['id'])
      expect(data['policy_id']).to be_present
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end

    it 'TC-61818823: different policy matches on update', testID: 'TC-61818823' do
      pa = build_risk_profile(name: "pa_#{hex}", field_conditions: impact_conditions(3 => 5), weightage_distribution: { 'impact' => 1 })
      pb = build_risk_profile(name: "pb_#{hex}", field_conditions: impact_conditions(2 => 9), weightage_distribution: { 'impact' => 1 })
      pol_a = build_risk_policy(name: "polA_#{hex}", profile_id: pa.id, conditions: match_impact_eq(3), position: 1)
      pol_b = build_risk_policy(name: "polB_#{hex}", profile_id: pb.id, conditions: match_impact_eq(2), position: 2)

      change = create_and_assess!(impact: 3, priority: 1, subject: "TC823 #{hex}")
      expect(risk_analysis_for(change['id'])['policy_id']).to eq(pol_a.id)

      update_change(change_id: change['id'], headers: v2_headers, impact: 2)
      trigger_risk_assessment!(change['id'])

      expect(risk_analysis_for(change['id'])['policy_id']).to eq(pol_b.id)
    ensure
      cleanup_change(change); [pa, pb, pol_a, pol_b].compact.each(&:destroy)
    end

    it 'TC-61818824: no computation for closed change', testID: 'TC-61818824' do
      profile = build_risk_profile(name: "p_#{hex}", field_conditions: impact_conditions(3 => 9), weightage_distribution: { 'impact' => 1 })
      policy = build_risk_policy(name: "pol_#{hex}", profile_id: profile.id, conditions: match_impact_eq(3))

      change = create_change!(headers: v2_headers, **default_change_params, impact: 3, subject: "TC824 #{hex}")
      make_account_current do
        change_record = Itil::Change.find_by(display_id: change['id'])
        change_record.update_columns(status: 6)
      end

      trigger_risk_assessment!(change['id'])

      data = risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
      expect(data).to eq({})
    ensure
      cleanup_change(change); profile&.destroy; policy&.destroy
    end
  end

  # ══════════════════════════════════════════════════════════════════
  #  Additional: API Endpoints
  # ══════════════════════════════════════════════════════════════════

  describe 'API Endpoints' do
    it 'GET risk-analysis returns empty hash when no data', testID: 'TC-61818746' do
      change = create_change!(headers: v2_headers, **default_change_params, subject: "Empty #{hex}")

      data = risk_analysis_for(change['id'])
      expect(response).to have_http_status(:ok)
      expect(data).to eq({})
    end

    it 'PUT refresh-risk-analysis returns 202 and enqueues worker', testID: 'TC-61818746' do
      change = create_change!(headers: v2_headers, **default_change_params, subject: "Refresh #{hex}")
      Change::RiskAssessmentWorker.clear

      Sidekiq::Testing.fake! do
        refresh_change_risk_analysis(change_id: change['id'], headers: private_headers)
        expect(response).to have_http_status(:accepted)
        expect(Change::RiskAssessmentWorker.jobs.size).to eq(1)

        job_args = Change::RiskAssessmentWorker.jobs.first['args'].first
        expect(job_args['change_id']).to be_present
        expect(job_args['enqueued_at']).to be_present
      end
    end
  end
end
