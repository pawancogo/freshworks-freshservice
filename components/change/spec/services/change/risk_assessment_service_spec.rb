# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Change::RiskAssessmentService, type: :model do
  let(:workspace) { double('Workspace', display_id: 1) }
  let(:change_attributes) do
    { 'priority' => 4, 'impact' => 2, 'risk' => 1, 'change_type' => 1,
      'status' => 1, 'urgency' => nil, 'category' => nil, 'sub_category' => nil,
      'item_category' => nil, 'group_id' => nil, 'department_id' => nil,
      'requester_id' => 1, 'owner_id' => nil }
  end
  let(:change) do
    c = double('Change', id: 100, workspace: workspace, workspace_id: 1, account_id: 1)
    allow(c).to receive(:attributes).and_return(change_attributes)
    allow(c).to receive(:risk).and_return(1)
    allow(c).to receive(:schema_less_data).and_return(nil)
    allow(c).to receive(:build_schema_less_data).and_return(schema_less_record)
    allow(c).to receive(:push_association_to_central)
    allow(c).to receive(:risk_policy_application_context=)
    c
  end

  let(:action_data) do
    {
      risk_assessment_sources: {
        risk_profile: { enabled: true, id: 42, weight: 70 },
        survey: { enabled: true, id: 99, weight: 30 }
      }
    }.with_indifferent_access
  end

  let(:risk_assessment_config) { action_data[:risk_assessment_sources] }
  let(:matched_policy) do
    double('RiskPolicy',
           id: 10,
           name: 'Matched risk policy',
           workspace_id: 1,
           risk_profile_id: 42,
           survey_id: 99,
           action_data: action_data,
           risk_assessment_config: risk_assessment_config,
           highest_severity?: false,
           name: 'Major policy',
           workspace_id: 1,
           workspace: workspace)
  end

  let(:risk_profile) do
    double('RiskProfile', id: 42, workspace_id: 1, name: 'Major profile')
  end

  let(:score_result) do
    double('ScoreResult', score: 0.75, risk_score_details: [
      { 'name' => 'priority', 'value' => '4', 'operator' => 'is' },
      { 'name' => 'impact', 'value' => '2', 'operator' => 'is' }
    ])
  end

  let(:schema_less_record) { double('SchemaLessData') }

  let(:account) { double('Account', id: 1, risk_profiles: risk_profiles_scope) }
  let(:risk_profiles_scope) { double('RiskProfilesScope') }

  let(:entity_hash) { { priority: 4, impact: 2, risk: 1, change_type: 1, status: 1 } }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:itsm_change_risk_mgmt?).and_return(true)
    allow(Change::ChangeBlueprint).to receive(:render_as_hash).and_return(entity_hash)
    allow(change).to receive(:custom_field_values_for_api).and_return({})
    allow(change).to receive(:custom_planning_field_hash).and_return([])
  end

  describe '#call' do
    let(:update_risk_service) { instance_double(Change::UpdateRiskService, compute_risk_level: 3, call: nil) }

    context 'when a matching policy and risk profile exist' do
      before do
        matcher = double('PolicyMatcherService', find_matching_policy: matched_policy)
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(matcher)
        allow(risk_profiles_scope).to receive(:find_by).with(id: 42).and_return(risk_profile)

        calc = double('ScoreCalculationService', call: score_result)
        allow(RiskProfiles::ScoreCalculationService).to receive(:new).and_return(calc)

        allow(schema_less_record).to receive(:risk_score=)
        allow(schema_less_record).to receive(:risk_policy_id=)
        allow(schema_less_record).to receive(:risk_profile_id=)
        allow(schema_less_record).to receive(:score_details=)
        allow(schema_less_record).to receive(:save!)

        allow(Change::UpdateRiskService).to receive(:new).and_return(update_risk_service)
        allow(change).to receive(:updated_at).and_return(Time.current)
      end

      it 'finds the matching policy using entity hash and workspace scoper' do
        expect(Policy::Policies::PolicyMatcherService).to receive(:new).with(
          entity_hash: hash_including('priority' => 4, 'impact' => 2),
          workspace: workspace,
          module_type: :change,
          policy_type: :risk_policy
        )

        described_class.new(change).call
      end

      it 'calculates score using the risk profile' do
        expect(RiskProfiles::ScoreCalculationService).to receive(:new).with(
          entity_hash: hash_including('priority' => 4, 'impact' => 2),
          risk_profile: risk_profile
        )

        described_class.new(change).call
      end

      it 'persists the score and source snapshot to schema_less_data' do
        expect(schema_less_record).to receive(:risk_score=).with(nil)
        expect(schema_less_record).to receive(:risk_policy_id=).with(10)
        expect(schema_less_record).to receive(:risk_profile_id=).with(42)
        expect(schema_less_record).to receive(:score_details=) do |json|
          details = JSON.parse(json)
          profile_source = details['sources']['risk_profile']
          expect(profile_source['weight']).to eq(0.7)
          expect(profile_source['score']).to eq(52.49999999999999)
          expect(profile_source['factors']).to eq([
            { 'name' => 'priority', 'value' => '4', 'operator' => 'is' },
            { 'name' => 'impact', 'value' => '2', 'operator' => 'is' }
          ])
        end
        expect(schema_less_record).to receive(:save!)

        described_class.new(change).call
      end

      it 'exposes the matched policy' do
        service = described_class.new(change)
        service.call

        expect(service.matched_policy).to eq(matched_policy)
        expect(service.risk_score).to be_nil
      end

      it 'persists factors as a flat array of matched conditions' do
        expect(schema_less_record).to receive(:score_details=) do |json|
          factors = JSON.parse(json).dig('sources', 'risk_profile', 'factors')
          expect(factors).to be_an(Array)
          factors.each { |f| expect(f).to have_key('name') }
        end

        described_class.new(change).call
      end
    end

    context 'when policy has only profile source (no survey)' do
      let(:profile_only_action_data) do
        {
          risk_assessment_sources: {
            risk_profile: { enabled: true, id: 42, weight: 100 }
          }
        }.with_indifferent_access
      end
      let(:profile_only_policy) do
        double('RiskPolicy',
               id: 10,
               name: 'Profile-only policy',
               workspace_id: 1,
               risk_profile_id: 42,
               survey_id: nil,
               action_data: profile_only_action_data,
               risk_assessment_config: profile_only_action_data[:risk_assessment_sources],
               highest_severity?: false,
               name: 'Profile-only policy',
               workspace_id: 1,
               workspace: workspace)
      end

      before do
        matcher = double('PolicyMatcherService', find_matching_policy: profile_only_policy)
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(matcher)
        allow(risk_profiles_scope).to receive(:find_by).with(id: 42).and_return(risk_profile)

        calc = double('ScoreCalculationService', call: score_result)
        allow(RiskProfiles::ScoreCalculationService).to receive(:new).and_return(calc)

        allow(schema_less_record).to receive(:risk_score=)
        allow(schema_less_record).to receive(:risk_policy_id=)
        allow(schema_less_record).to receive(:risk_profile_id=)
        allow(schema_less_record).to receive(:score_details=)
        allow(schema_less_record).to receive(:save!)

        allow(Change::UpdateRiskService).to receive(:new).and_return(update_risk_service)
        allow(change).to receive(:updated_at).and_return(Time.current)
      end

      it 'snapshots only profile source without survey' do
        expect(schema_less_record).to receive(:score_details=) do |json|
          sources = JSON.parse(json)['sources']
          expect(sources).to have_key('risk_profile')
          expect(sources).not_to have_key('survey')
        end

        described_class.new(change).call
      end
    end

    context 'when no policy matches' do
      let(:basic_risk_service) { double('BasicRiskAwarenessService', call: nil) }

      before do
        matcher = double('PolicyMatcherService', find_matching_policy: nil)
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(matcher)
        allow(Change::ServiceObjects::BasicRiskAwarenessService).to receive(:new).with(change).and_return(basic_risk_service)
      end

      it 'does not calculate score or persist' do
        expect(RiskProfiles::ScoreCalculationService).not_to receive(:new)
        expect(change).not_to receive(:build_schema_less_data)

        service = described_class.new(change)
        service.call

        expect(service.risk_score).to be_nil
      end

      it 'invokes basic risk awareness fallback' do
        expect(basic_risk_service).to receive(:call)

        described_class.new(change).call
      end
    end

    context 'when policy has no risk_profile_id' do
      let(:update_risk_service) { instance_double(Change::UpdateRiskService, compute_risk_level: nil, call: nil) }

      let(:no_profile_action_data) do
        {
          risk_assessment_sources: {
            survey: { enabled: true, id: 99, weight: 100 }
          }
        }.with_indifferent_access
      end
      let(:policy_no_profile) do
        double('RiskPolicy',
               id: 10,
               name: 'No-profile policy',
               workspace_id: 1,
               risk_profile_id: nil,
               survey_id: 99,
               action_data: no_profile_action_data,
               risk_assessment_config: no_profile_action_data[:risk_assessment_sources],
               highest_severity?: false,
               name: 'Survey-only policy',
               workspace_id: 1,
               workspace: workspace)
      end

      before do
        matcher = double('PolicyMatcherService', find_matching_policy: policy_no_profile)
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(matcher)

        allow(schema_less_record).to receive(:risk_score=)
        allow(schema_less_record).to receive(:risk_policy_id=)
        allow(schema_less_record).to receive(:risk_profile_id=)
        allow(schema_less_record).to receive(:score_details=)
        allow(schema_less_record).to receive(:save!)

        allow(Change::UpdateRiskService).to receive(:new).and_return(update_risk_service)
        allow(change).to receive(:updated_at).and_return(Time.current)
      end

      it 'does not calculate profile score but persists snapshot' do
        expect(RiskProfiles::ScoreCalculationService).not_to receive(:new)
        expect(schema_less_record).to receive(:save!)

        described_class.new(change).call
      end
    end

    context 'when risk profile is not found in DB' do
      let(:update_risk_service) { instance_double(Change::UpdateRiskService, compute_risk_level: nil, call: nil) }

      before do
        matcher = double('PolicyMatcherService', find_matching_policy: matched_policy)
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(matcher)
        allow(risk_profiles_scope).to receive(:find_by).with(id: 42).and_return(nil)

        allow(schema_less_record).to receive(:risk_score=)
        allow(schema_less_record).to receive(:risk_policy_id=)
        allow(schema_less_record).to receive(:risk_profile_id=)
        allow(schema_less_record).to receive(:score_details=)
        allow(schema_less_record).to receive(:save!)

        allow(Change::UpdateRiskService).to receive(:new).and_return(update_risk_service)
        allow(change).to receive(:updated_at).and_return(Time.current)
      end

      it 'does not calculate score but persists the snapshot' do
        expect(RiskProfiles::ScoreCalculationService).not_to receive(:new)
        expect(schema_less_record).to receive(:save!)

        described_class.new(change).call
      end
    end
  end

  describe 'risk_policy_application_context (sheet test cases)' do
    let(:workspace) { double('Workspace', display_id: 1) }
    let(:change) { double('Change', id: 100, workspace: workspace) }
    let(:service) { described_class.new(change) }

    before do
      service.instance_variable_set(:@score_details, { computed_risk: 3 })
      service.instance_variable_set(:@matched_policy, matched_policy)
      allow(change).to receive(:read_attribute).with(:risk).and_return(1)
      allow(change).to receive(:risk).and_return(1)
    end

    def assign_and_capture_context!(schema_less:)
      allow(change).to receive(:schema_less_data).and_return(schema_less)
      captured = nil
      allow(change).to receive(:risk_policy_application_context=) { |ctx| captured = ctx }
      service.send(:assign_risk_policy_application_context!)
      captured
    end

    it 'TC-2: records previous_risk_score when risk_score is present on schema_less_data' do
      sl = double('SchemaLessData')
      allow(sl).to receive(:risk_score).and_return(87.3)
      ctx = assign_and_capture_context!(schema_less: sl)
      expect(ctx[:previous_risk_score]).to eq(87)
    end

    it 'TC-10: sets previous_risk_score to floor of schema_less risk_score' do
      sl = double('SchemaLessData')
      allow(sl).to receive(:risk_score).and_return(10.7)
      ctx = assign_and_capture_context!(schema_less: sl)
      expect(ctx[:previous_risk_score]).to eq(10)
    end

    it 'TC-13: when schema_less_data is nil, previous_risk_score is nil' do
      ctx = assign_and_capture_context!(schema_less: nil)
      expect(ctx[:previous_risk_score]).to be_nil
    end

    it 'TC-15: raises when risk_score is not numeric (floor not available)' do
      sl = double('SchemaLessData')
      allow(sl).to receive(:risk_score).and_return('not_a_number')
      expect { assign_and_capture_context!(schema_less: sl) }.to raise_error(NoMethodError)
    end

    it 'TC-16: floors negative risk_score on schema_less_data' do
      sl = double('SchemaLessData')
      allow(sl).to receive(:risk_score).and_return(-5.2)
      ctx = assign_and_capture_context!(schema_less: sl)
      expect(ctx[:previous_risk_score]).to eq(-6)
    end

    it 'TC-17: floors zero risk_score on schema_less_data' do
      sl = double('SchemaLessData')
      allow(sl).to receive(:risk_score).and_return(0)
      ctx = assign_and_capture_context!(schema_less: sl)
      expect(ctx[:previous_risk_score]).to eq(0)
    end

    it 'TC-24: raises when risk_score string has invalid numeric shape for floor' do
      sl = double('SchemaLessData')
      allow(sl).to receive(:risk_score).and_return('10.5.6')
      expect { assign_and_capture_context!(schema_less: sl) }.to raise_error(NoMethodError)
    end

    it 'TC-25: floors a very large numeric risk_score' do
      sl = double('SchemaLessData')
      allow(sl).to receive(:risk_score).and_return(1.23e30)
      ctx = assign_and_capture_context!(schema_less: sl)
      expect(ctx[:previous_risk_score]).to eq(1.23e30.floor)
    end

    it 'TC-26: floors a very small positive decimal risk_score' do
      sl = double('SchemaLessData')
      allow(sl).to receive(:risk_score).and_return(0.0001)
      ctx = assign_and_capture_context!(schema_less: sl)
      expect(ctx[:previous_risk_score]).to eq(0)
    end

    it 'TC-27: ignores irrelevant attributes on schema_less_data when reading risk_score' do
      sl = double('SchemaLessData')
      allow(sl).to receive(:risk_score).and_return(55)
      allow(sl).to receive(:unrelated_field).and_return('noise')
      ctx = assign_and_capture_context!(schema_less: sl)
      expect(ctx[:previous_risk_score]).to eq(55)
    end

    it 'TC-29: floors risk_score with floating-point precision before storing previous_risk_score' do
      sl = double('SchemaLessData')
      allow(sl).to receive(:risk_score).and_return(52.49999999999999)
      ctx = assign_and_capture_context!(schema_less: sl)
      expect(ctx[:previous_risk_score]).to eq(52)
    end

    it 'TC-30: does not crash when schema_less_data is missing; previous_risk_score is nil' do
      ctx = assign_and_capture_context!(schema_less: nil)
      expect(ctx[:previous_risk_score]).to be_nil
      expect(ctx[:previous_risk]).to eq(1)
    end

    it 'TC-35: snapshot hash always has the same keys for previous_risk and previous_risk_score' do
      sl_with_score = double('SchemaLessData')
      allow(sl_with_score).to receive(:risk_score).and_return(10.2)
      sl_nil_score = double('SchemaLessData')
      allow(sl_nil_score).to receive(:risk_score).and_return(nil)
      expected_keys = %i[previous_risk previous_risk_score].to_set
      [sl_with_score, sl_nil_score, nil].each do |sl|
        ctx = assign_and_capture_context!(schema_less: sl)
        expect(ctx.keys.to_set).to eq(expected_keys)
      end
    end
  end
end
