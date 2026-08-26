# frozen_string_literal: true

require_relative '../../spec_helper'
require 'sidekiq/testing'

describe Itil::Change, type: :model do
  before { @agent.make_current }

  include Itil::ChangeHelper
  include Itil::AdminHelper
  include Itil::ItilModuleHelper

  before_all do
    ActsAsTenant.current_tenant = @account
    @requester = add_new_user(@account)
  end

  describe '#collect_model_changes' do
    context 'change risk policy activity' do

      def stub_minimal_collect_model_changes_path!(chg)
        chg.instance_variable_set(:@model_changes, nil)
        allow(chg).to receive(:saved_changes?).and_return(false)
        allow(chg).to receive(:changes).and_return({})
        allow(chg).to receive(:custom_field).and_return(Struct.new(:previous_changes).new({}))
        allow(chg).to receive(:human_readable_planned_effort_in_model_changes)
        allow(chg).to receive(:ignore_due_by_activity?).and_return(false)
      end

      before do
        @change = create_change
        allow(@change).to receive(:central_v2_operation).and_return(:update)
      end

      it 'TC-61821561: Verify that no activity log entry is created for an action on a change request that does not have Change Risk enabled', testID: '61821561' do
        stub_minimal_collect_model_changes_path!(@change)
        allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(false)
        application_context = {
          previous_risk: 1,
          previous_risk_score: 10,
          risk_level_changed_by_policy: true
        }
        @change.risk_policy_application_context = application_context
        @change.send(:collect_model_changes)
        central = @change.instance_variable_get(:@central_changes)
        expect(central[:change_risk_policy]).to be_nil
        expect(@change.risk_policy_application_context).to eq(application_context)
      end

      it 'skips merge from collect_model_changes when itsm change risk is on but risk was not from policy computation (false)' do
        stub_minimal_collect_model_changes_path!(@change)
        allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true)
        @change.risk_calculated_by_policy_computation = false
        @change.risk_policy_application_context = { previous_risk: 1, previous_risk_score: 10 }

        expect(@change).not_to receive(:merge_change_risk_policy_activity_into_central_changes!)

        @change.send(:collect_model_changes)
      end

      it 'skips merge from collect_model_changes when policy computation flag is unset (nil) — second && on line 1414' do
        stub_minimal_collect_model_changes_path!(@change)
        allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true)
        @change.risk_calculated_by_policy_computation = nil
        @change.risk_policy_application_context = { previous_risk: 1, previous_risk_score: 10 }

        expect(@change).not_to receive(:merge_change_risk_policy_activity_into_central_changes!)

        @change.send(:collect_model_changes)
      end

      it 'skips merge from collect_model_changes when acc is nil at the risk check (acc&.itsm_change_risk_mgmt? short-circuits)' do
        real_account = Account.current
        ch_cal = create_change
        allow(ch_cal).to receive(:central_v2_operation).and_return(:update)
        stub_minimal_collect_model_changes_path!(ch_cal)
        ch_cal.risk_calculated_by_policy_computation = true
        ch_cal.risk_policy_application_context = { previous_risk: 1, previous_risk_score: 10 }
        allow(ch_cal).to receive(:merge_change_risk_policy_activity_into_central_changes!)

        account_calls = 0
        allow(Account).to receive(:current) do
          account_calls += 1
          real_account
        end
        ch_cal.send(:collect_model_changes)
        n = account_calls

        ch_nil = create_change
        allow(ch_nil).to receive(:central_v2_operation).and_return(:update)
        stub_minimal_collect_model_changes_path!(ch_nil)
        ch_nil.risk_calculated_by_policy_computation = true
        ch_nil.risk_policy_application_context = { previous_risk: 1, previous_risk_score: 10 }

        expect(ch_nil).not_to receive(:merge_change_risk_policy_activity_into_central_changes!)

        j = 0
        allow(Account).to receive(:current) do
          j += 1
          (j == n) ? nil : real_account
        end
        ch_nil.send(:collect_model_changes)
        expect(j).to eq(n)
      end

      it 'invokes merge_change_risk_policy_activity_into_central_changes! from collect_model_changes when change risk and policy computation are on' do
        stub_minimal_collect_model_changes_path!(@change)

        current_account = Account.current
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(true)

        schema_less = instance_double(
          Change::SchemaLessData,
          risk_policy_id: 10,
          risk_profile_id: 42,
          risk_score: 87.3,
          parsed_score_details: { 'sources' => { 'risk_profile' => { 'score' => 52.5 } } }
        )
        risk_policy = instance_double(Policy::Change::RiskPolicy, id: 10, name: 'Major policy', workspace_id: 2)
        risk_profile = instance_double(RiskProfiles::RiskProfile, id: 42, name: 'Major profile')
        change_policies_relation = double('change_risk_policies_relation')
        risk_profiles_relation = double('risk_profiles_relation')
        allow(current_account).to receive(:change_risk_policies).and_return(change_policies_relation)
        allow(change_policies_relation).to receive(:find_by).with(id: 10).and_return(risk_policy)
        allow(current_account).to receive(:risk_profiles).and_return(risk_profiles_relation)
        allow(risk_profiles_relation).to receive(:find_by).with(id: 42).and_return(risk_profile)

        allow(@change).to receive(:schema_less_data).and_return(schema_less)
        allow(@change).to receive(:read_attribute).and_wrap_original do |m, attr|
          (attr == :risk) ? 3 : m.call(attr)
        end

        @change.risk_calculated_by_policy_computation = true
        @change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10,
          risk_level_changed_by_policy: true
        }

        @change.send(:collect_model_changes)

        central = @change.instance_variable_get(:@central_changes)
        expect(central[:change_risk_policy]).to match(
          policy: {
            id: 10,
            name: 'Major policy',
            workspace_id: 2,
            risk_profile: { id: 42, name: 'Major profile' }
          },
          risk: [1, 3],
          risk_score: [10, 87],
          profile_score: 52
        )
      end
    end
  end

  describe '#merge_change_risk_policy_activity_into_central_changes!' do
    let(:merge_change) { Itil::Change.new }
    let(:merge_account) { instance_double(Account) }
    let(:change_policies_relation) { double('change_risk_policies_relation') }
    let(:risk_profiles_relation) { double('risk_profiles_relation') }
    let(:merge_schema_less) do
      instance_double(
        Change::SchemaLessData,
        risk_policy_id: 10,
        risk_profile_id: 42,
        risk_score: 87.3,
        parsed_score_details: { 'sources' => { 'risk_profile' => { 'score' => 52.5 } } }
      )
    end
    let(:merge_risk_policy) { instance_double(Policy::Change::RiskPolicy, id: 10, name: 'Major policy', workspace_id: 2) }
    let(:merge_risk_profile) { instance_double(RiskProfiles::RiskProfile, id: 42, name: 'Major profile') }

    before do
      allow(Account).to receive(:current).and_return(merge_account)
      allow(merge_account).to receive(:id).and_return(1)
      allow(merge_account).to receive(:itsm_change_risk_mgmt?).and_return(true)
      allow(merge_account).to receive(:change_risk_policies).and_return(change_policies_relation)
      allow(change_policies_relation).to receive(:find_by).with(id: 10).and_return(merge_risk_policy)
      allow(merge_account).to receive(:risk_profiles).and_return(risk_profiles_relation)
      allow(risk_profiles_relation).to receive(:find_by).with(id: 42).and_return(merge_risk_profile)
      merge_change.risk_calculated_by_policy_computation = true
      allow(merge_change).to receive(:schema_less_data).and_return(merge_schema_less)
      allow(merge_change).to receive(:read_attribute).with(:risk).and_return(3)
    end

    context 'when merge is skipped (early return or missing policy row)' do
      it 'returns early when risk_policy_application_context is blank' do
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.risk_policy_application_context = nil
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)).to eq({})
      end

      it 'returns early when risk_policy_application_context is false (blank?)' do
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.risk_policy_application_context = false
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)).to eq({})
      end

      it 'returns early when risk_policy_application_context is an empty hash' do
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.risk_policy_application_context = {}
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)).to eq({})
      end

      it 'returns early when previous_risk in context is nil' do
        merge_change.risk_policy_application_context = {
          previous_risk: nil,
          previous_risk_score: 10
        }
        allow(merge_change).to receive(:read_attribute).with(:risk).and_return(3)
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]).to be_nil
      end

      it 'returns early when new risk (read_attribute) is nil' do
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        allow(merge_change).to receive(:read_attribute).with(:risk).and_return(nil)
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]).to be_nil
      end

      it 'does not set change_risk_policy when risk policy row is missing' do
        allow(change_policies_relation).to receive(:find_by).with(id: 10).and_return(nil)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10,
          risk_level_changed_by_policy: true
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]).to be_nil
      end

      it 'returns nil when schema_less_data is nil (safe navigation on sl before policy lookup)' do
        allow(merge_change).to receive(:schema_less_data).and_return(nil)
        allow(change_policies_relation).to receive(:find_by).with(id: nil).and_return(nil)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]).to be_nil
      end

      it 'TC-61821560: Verify no change_risk_policy central entry when the risk level did not change (policy re-run without level delta)', testID: '61821560' do
        allow(merge_change).to receive(:read_attribute).with(:risk).and_return(1)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]).to be_nil
      end
    end

    context 'when building policy payload (policy, optional profile)' do
      it 'TC-61821552: Verify that the change risk field update activity entry shows the risk score, automatic score', testID: '61821552' do
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10,
          risk_level_changed_by_policy: true
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]).to match(
          policy: {
            id: 10,
            name: 'Major policy',
            workspace_id: 2,
            risk_profile: { id: 42, name: 'Major profile' }
          },
          risk: [1, 3],
          risk_score: [10, 87],
          profile_score: 52
        )
      end

      it 'includes profile_score 0 when dig returns zero (ps.floor when ps is 0, not nil)' do
        merge_schema_zero = instance_double(
          Change::SchemaLessData,
          risk_policy_id: 10,
          risk_profile_id: 42,
          risk_score: 10.0,
          parsed_score_details: { 'sources' => { 'risk_profile' => { 'score' => 0.0 } } }
        )
        allow(merge_change).to receive(:schema_less_data).and_return(merge_schema_zero)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)[:change_risk_policy][:profile_score]).to eq(0)
      end

      it 'omits :risk_profile from policy when schema_less has no risk_profile_id' do
        merge_schema_no_profile = instance_double(
          Change::SchemaLessData,
          risk_policy_id: 10,
          risk_profile_id: nil,
          risk_score: 87.3,
          parsed_score_details: { 'sources' => { 'risk_profile' => { 'score' => 50.0 } } }
        )
        allow(merge_change).to receive(:schema_less_data).and_return(merge_schema_no_profile)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        policy = merge_change.instance_variable_get(:@central_changes)[:change_risk_policy][:policy]
        expect(policy).to include(id: 10, name: 'Major policy', workspace_id: 2)
        expect(policy).not_to have_key(:risk_profile)
      end

      it 'omits :risk_profile from policy when risk profile row is missing' do
        allow(risk_profiles_relation).to receive(:find_by).with(id: 42).and_return(nil)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        policy = merge_change.instance_variable_get(:@central_changes)[:change_risk_policy][:policy]
        expect(policy).not_to have_key(:risk_profile)
      end

      it 'sets @central_changes[:change_risk_policy] to the emptied hash when merge_change_risk_policy_deltas! clears the payload' do
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        allow(merge_change).to receive(:merge_change_risk_policy_deltas!).and_wrap_original do |m, payload, ctx|
          m.call(payload, ctx)
          payload.clear
        end
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        expect(merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]).to eq({})
      end
    end

    context 'merge_change_risk_policy_deltas! (score details and nil handling)' do
      it 'treats nil sl as no score or details (direct private call)' do
        allow(merge_change).to receive(:schema_less_data).and_return(nil)
        allow(merge_change).to receive(:read_attribute).with(:risk).and_return(2)
        payload = { policy: { id: 1, name: 'P', workspace_id: 1 } }
        ctx = { previous_risk: 1, previous_risk_score: 5.4 }
        merge_change.send(:merge_change_risk_policy_deltas!, payload, ctx)
        expect(payload[:risk_score]).to eq([5, nil])
        expect(payload).not_to have_key(:profile_score)
      end

      it 'omits :profile_score when merge_change_risk_policy_deltas! has no hash parsed_score_details' do
        merge_schema_no_details = instance_double(
          Change::SchemaLessData,
          risk_policy_id: 10,
          risk_profile_id: 42,
          risk_score: 87.3,
          parsed_score_details: nil
        )
        allow(merge_change).to receive(:schema_less_data).and_return(merge_schema_no_details)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        policy_row = merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]
        expect(policy_row).to include(risk: [1, 3], risk_score: [10, 87])
        expect(policy_row).not_to have_key(:profile_score)
      end

      it 'omits :profile_score when parsed score details are not a Hash' do
        merge_schema_bad_details = instance_double(
          Change::SchemaLessData,
          risk_policy_id: 10,
          risk_profile_id: 42,
          risk_score: 87.3,
          parsed_score_details: []
        )
        allow(merge_change).to receive(:schema_less_data).and_return(merge_schema_bad_details)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        policy_row = merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]
        expect(policy_row).not_to have_key(:profile_score)
      end

      it 'omits :profile_score when risk profile score is absent in details (dig is nil)' do
        merge_schema_no_dig = instance_double(
          Change::SchemaLessData,
          risk_policy_id: 10,
          risk_profile_id: 42,
          risk_score: 87.3,
          parsed_score_details: { 'sources' => { 'risk_profile' => {} } }
        )
        allow(merge_change).to receive(:schema_less_data).and_return(merge_schema_no_dig)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        policy_row = merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]
        expect(policy_row).not_to have_key(:profile_score)
      end

      it 'carries through nil floored old risk score in risk_score when previous_risk_score is nil' do
        allow(merge_change).to receive(:read_attribute).with(:risk).and_return(3)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: nil
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        policy_row = merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]
        expect(policy_row[:risk_score]).to eq([nil, 87])
      end

      it 'uses nil for new floored risk score when schema risk_score is nil' do
        merge_sl_nil_score = instance_double(
          Change::SchemaLessData,
          risk_policy_id: 10,
          risk_profile_id: 42,
          risk_score: nil,
          parsed_score_details: { 'sources' => { 'risk_profile' => { 'score' => 30.0 } } }
        )
        allow(merge_change).to receive(:schema_less_data).and_return(merge_sl_nil_score)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        policy_row = merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]
        expect(policy_row[:risk_score]).to eq([10, nil])
      end

      it 'when schema_less is nil in merge_change_risk_policy_deltas! only, omits profile_score and nils risk_score new value' do
        allow(merge_change).to receive(:schema_less_data).and_return(merge_schema_less, nil)
        merge_change.risk_policy_application_context = {
          previous_risk: 1,
          previous_risk_score: 10
        }
        merge_change.instance_variable_set(:@central_changes, {})
        merge_change.send(:merge_change_risk_policy_activity_into_central_changes!)

        policy_row = merge_change.instance_variable_get(:@central_changes)[:change_risk_policy]
        expect(policy_row[:risk_score]).to eq([10, nil])
        expect(policy_row).not_to have_key(:profile_score)
      end
    end
  end
end
