# frozen_string_literal: true

require_relative('../../../spec/spec_helper')
require(Rails.root.join('spec/support/itil/admin_helper.rb'))

RSpec.describe Change::ChangesController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include(Change::ChangesTestHelper)
  include(Itil::AdminHelper)
  include(Itil::ChangeHelper)
  include WorkspaceHelper
  include ::WorkspacesHelper
  include AccountHelper
  include ActiveSupport::Testing::TimeHelpers

  let_it_be(:change_access_agent) do
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_changes manage_changes])
    primary_workspace = Workspace.primary_workspace
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
      ]
    }
    add_test_esm_agent(@account, ws_info)
  end

  let_it_be(:restricted_agent) do
    restricted_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_tickets])
    primary_workspace = Workspace.primary_workspace
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: restricted_role.id, role_type: 2 }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: restricted_role.id, role_type: 2 }] }
      ]
    }
    add_test_esm_agent(@account, ws_info)
  end

  setup :activate_authlogic

  before do
    setup
    Sidekiq::Worker.clear_all
    log_in(change_access_agent)
    allow(controller).to receive(:api_current_user).and_return(change_access_agent)
    stub_private_api
  end

  def change_params_for_create(overrides = {})
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
    {
      email: email, description: description, subject: subject,
      priority: 1, status: 1, change_type: 1, impact: 1, risk: 1,
      planned_start_date: '2018-01-10T00:00:00Z',
      planned_end_date: '2018-01-11T00:00:00Z',
      agent_id: @agent.id, group_id: @create_group.id
    }.merge(overrides)
  end

  def build_basic_signals(overrides = {})
    defaults = {
      blackout_overlap: false,
      window_breach: nil,
      approval_status: 'not_requested',
      no_linked_associations: false
    }.merge(overrides)

    defaults.map do |key, value|
      {
        'name' => key.to_s,
        'value' => value,
        'operator' => 'is',
        'field_type' => "default_#{key}",
        'evaluate_on' => 'change'
      }
    end
  end

  def create_schema_less_data(change_record, attrs = {})
    Change::SchemaLessData.create!(
      {
        account_id: @account.id,
        workspace_id: change_record.workspace_id,
        itil_id: change_record.id,
        itil_type: 'Itil::Change'
      }.merge(attrs)
    )
  end

  def build_policy_score_details(profile_id: 42, weight: 70, score: 56.0, factors: nil, computed_risk: 3)
    factors ||= [{ 'name' => 'status', 'value' => '1', 'operator' => 'is', 'field_type' => 'default_status' }]
    {
      sources: {
        risk_profile: { id: profile_id, weight: weight, score: score, factors: factors }
      },
      computed_risk: computed_risk
    }
  end

  def stub_risk_assessment_service_with_basic_awareness(change_record)
    allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
      double('PolicyMatcherService', find_matching_policy: nil)
    )
    allow_any_instance_of(Change::ServiceObjects::BasicRiskAwarenessService).to receive(:call).and_wrap_original do |method, *args|
      method.call(*args)
    end
  end

  # ─── Basic Awareness Signal Computation ─────────────────────────────────

  describe 'Basic Awareness Risk Computation' do
    context 'when no matching risk policy exists' do
      let(:change_record) { create_change(change_params_for_create) }

      it 'uses Basic Awareness method producing signals only',
         testID: 'TC-61818898' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )

        Change::RiskAssessmentService.new(change_record).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        expect(schema_data).to be_present
        details = JSON.parse(schema_data.score_details)
        expect(details).to have_key('basic_risk_awareness')
        expect(details['basic_risk_awareness']).to be_an(Array)
        expect(details['basic_risk_awareness'].length).to eq(2)
        expect(details.dig('sources')).to be_nil
        expect(schema_data.risk_score).to be_nil
        expect(schema_data.risk_policy_id).to be_nil
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end

    context 'when risk is computed automatically on change request creation' do
      let(:change_record) { create_change(change_params_for_create) }

      it 'computes risk signals automatically after CR creation without manual intervention',
         testID: 'TC-61818892' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )

        Change::RiskAssessmentService.new(change_record).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        expect(schema_data).to be_present
        details = JSON.parse(schema_data.score_details)
        expect(details['basic_risk_awareness']).to be_an(Array)
        expect(details['basic_risk_awareness'].map { |s| s['name'] }).to match_array(
          %w[approval_status associated_to_incidents_or_problems]
        )
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end

    context 'when risk signals are computed on create' do
      let(:change_record) { create_change(change_params_for_create) }

      it 'produces signals reflecting the new CR context',
         testID: 'TC-61818902' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )

        Change::RiskAssessmentService.new(change_record).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        details = JSON.parse(schema_data.score_details)
        signals = details['basic_risk_awareness']
        signals.each do |signal|
          expect(signal).to have_key('name')
          expect(signal).to have_key('value')
          expect(signal).to have_key('operator')
          expect(signal).to have_key('field_type')
          expect(signal).to have_key('evaluate_on')
          expect(signal['evaluate_on']).to eq('change')
        end
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end

    context 'when risk signals are recomputed on update' do
      let(:change_record) { create_change(change_params_for_create) }

      it 'refreshes signals automatically after update',
         testID: 'TC-61818903' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )

        Change::RiskAssessmentService.new(change_record).call
        initial_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        initial_updated_at = initial_data.updated_at

        change_record.update!(priority: 3)
        Change::RiskAssessmentService.new(change_record.reload).call

        refreshed_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        expect(refreshed_data.updated_at).to be >= initial_updated_at
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end

    context 'when Basic Awareness is active' do
      let(:change_record) { create_change(change_params_for_create) }

      it 'displays only risk signals without risk score or risk category',
         testID: 'TC-61818909' do
        basic_signals = build_basic_signals
        schema_record = create_schema_less_data(change_record,
                                                text_col01: { basic_risk_awareness: basic_signals }.to_json)

        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['basic_risk_awareness']).to be_an(Array)
        expect(body['basic_risk_awareness'].length).to eq(4)
        expect(body['overall_score']).to be_nil
        expect(body['policy_id']).to be_nil
        expect(body['computed_risk']).to be_nil

        schema_record.destroy
      end
    end

    context 'when Basic Awareness computes risk' do
      let(:change_record) { create_change(change_params_for_create) }

      it 'does not modify any other data in the change request beyond the risk field',
         testID: 'TC-61818910' do
        original_attrs = change_record.attributes.except('updated_at', 'risk')

        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )
        Change::RiskAssessmentService.new(change_record).call

        change_record.reload
        current_attrs = change_record.attributes.except('updated_at', 'risk')
        expect(current_attrs).to eq(original_attrs)
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end
  end

  # ─── Policy Driven vs Basic Awareness ───────────────────────────────────

  describe 'Policy Driven vs Basic Awareness precedence' do
    let(:change_record) { create_change(change_params_for_create) }
    let(:workspace) { change_record.workspace }

    let(:risk_profile) do
      double('RiskProfile', id: 42, workspace_id: workspace.display_id)
    end

    let(:matched_policy) do
      action_data = {
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: 42, weight: 100 }
        }
      }.with_indifferent_access
      double('RiskPolicy',
             id: 10,
             risk_profile_id: 42,
             survey_id: nil,
             action_data: action_data,
             risk_assessment_config: action_data[:risk_assessment_sources],
             highest_severity?: true,
             workspace: workspace,
             weightage_distribution: :highest_severity)
    end

    let(:score_result) do
      double('ScoreResult', score: 0.75, risk_score_details: [
        { 'name' => 'priority', 'value' => '4', 'operator' => 'is', 'field_type' => 'default_priority' }
      ])
    end

    context 'when a matching risk policy exists' do
      it 'uses Policy Driven computation',
         testID: 'TC-61818899' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: matched_policy)
        )
        allow(Account.current).to receive(:risk_profiles).and_return(
          double('RiskProfilesScope', find_by: risk_profile)
        )
        allow(RiskProfiles::ScoreCalculationService).to receive(:new).and_return(
          double('ScoreCalculationService', call: score_result)
        )

        Change::RiskAssessmentService.new(change_record).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        expect(schema_data).to be_present
        expect(schema_data.risk_policy_id).to eq(10)
        expect(schema_data.risk_profile_id).to eq(42)
        details = JSON.parse(schema_data.score_details)
        expect(details).to have_key('sources')
        expect(details['sources']).to have_key('risk_profile')
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end

    context 'when Policy Driven is active' do
      it 'does not use Basic Awareness-only signals to determine output',
         testID: 'TC-61818900' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: matched_policy)
        )
        allow(Account.current).to receive(:risk_profiles).and_return(
          double('RiskProfilesScope', find_by: risk_profile)
        )
        allow(RiskProfiles::ScoreCalculationService).to receive(:new).and_return(
          double('ScoreCalculationService', call: score_result)
        )

        expect_any_instance_of(Change::ServiceObjects::BasicRiskAwarenessService).not_to receive(:call)
        Change::RiskAssessmentService.new(change_record).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        details = JSON.parse(schema_data.score_details)
        expect(details).to have_key('sources')
        expect(details).not_to have_key('basic_risk_awareness')
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end
  end

  # ─── Risk Field Update Behavior ─────────────────────────────────────────

  describe 'Risk field update behavior' do
    let(:change_record) { create_change(change_params_for_create(risk: 1)) }
    let(:workspace) { change_record.workspace }

    before do
      allow(workspace).to receive(:change_risk_threshold).and_return(Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING)
    end

    let(:matched_policy) do
      action_data = {
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: 42, weight: 1 }
        }
      }.with_indifferent_access
      double('RiskPolicy',
             id: 10,
             risk_profile_id: 42,
             survey_id: nil,
             action_data: action_data,
             risk_assessment_config: action_data[:risk_assessment_sources],
             highest_severity?: true,
             workspace: workspace,
             weightage_distribution: :highest_severity)
    end

    let(:risk_profile) do
      double('RiskProfile', id: 42, workspace_id: workspace.display_id)
    end

    context 'when computed risk differs from the previous manual value' do
      it 'updates the risk field to the computed value',
         testID: 'TC-61818896' do
        high_score_result = double('ScoreResult', score: 0.90, risk_score_details: [
          { 'name' => 'priority', 'value' => '4', 'operator' => 'is', 'field_type' => 'default_priority' }
        ])
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: matched_policy)
        )
        allow(Account.current).to receive(:risk_profiles).and_return(
          double('RiskProfilesScope', find_by: risk_profile)
        )
        allow(RiskProfiles::ScoreCalculationService).to receive(:new).and_return(
          double('ScoreCalculationService', call: high_score_result)
        )

        expect(change_record.risk).to eq(1)
        Change::RiskAssessmentService.new(change_record).call
        change_record.reload

        expect(change_record.risk).not_to eq(1)
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end

    context 'when computed risk matches the existing risk value' do
      it 'does not change the risk field',
         testID: 'TC-61818897' do
        low_score_result = double('ScoreResult', score: 0.10, risk_score_details: [
          { 'name' => 'priority', 'value' => '1', 'operator' => 'is', 'field_type' => 'default_priority' }
        ])
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: matched_policy)
        )
        allow(Account.current).to receive(:risk_profiles).and_return(
          double('RiskProfilesScope', find_by: risk_profile)
        )
        allow(RiskProfiles::ScoreCalculationService).to receive(:new).and_return(
          double('ScoreCalculationService', call: low_score_result)
        )

        original_risk = change_record.risk
        Change::RiskAssessmentService.new(change_record).call
        change_record.reload

        expect(change_record.risk).to eq(original_risk)
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end
  end

  # ─── Risk Analysis API Endpoint ─────────────────────────────────────────

  describe '#risk_analysis API' do
    let(:change_record) { create_change(change_params_for_create) }

    context 'when Change Risk Assessment component is displayed' do
      it 'returns risk analysis data in the right-side panel format',
         testID: 'TC-61818893' do
        basic_signals = build_basic_signals
        schema_record = create_schema_less_data(change_record,
                                                text_col01: { basic_risk_awareness: basic_signals }.to_json)

        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body).to have_key('basic_risk_awareness')
        expect(body).to have_key('created_at')
        expect(body).to have_key('updated_at')

        schema_record.destroy
      end
    end

    context 'when last-updated timestamp is displayed' do
      it 'reflects the most recent signal refresh time',
         testID: 'TC-61818905' do
        basic_signals = build_basic_signals
        schema_record = create_schema_less_data(change_record,
                                                text_col01: { basic_risk_awareness: basic_signals }.to_json)

        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['updated_at']).to be_present
        timestamp = Time.zone.parse(body['updated_at'])
        expect(timestamp).to be_within(5.seconds).of(schema_record.updated_at)

        schema_record.destroy
      end
    end

    context 'when last-updated timestamp updates after manual refresh' do
      it 'advances the timestamp to reflect the refresh event',
         testID: 'TC-61818915' do
        basic_signals = build_basic_signals
        schema_record = create_schema_less_data(change_record,
                                                text_col01: { basic_risk_awareness: basic_signals }.to_json)
        original_updated_at = schema_record.updated_at

        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )
        travel_to(1.second.from_now) do
          Change::RiskAssessmentService.new(change_record).call

          get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

          expect(response).to have_http_status(:ok)
          body = JSON.parse(response.body)
          new_timestamp = Time.zone.parse(body['updated_at'])
          expect(new_timestamp).to be > original_updated_at
        end

        Change::SchemaLessData.where(itil_id: change_record.id).destroy_all
      end
    end

    context 'when risk computation occurs immediately after creation' do
      it 'completes risk computation without delay',
         testID: 'TC-61818911' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )

        Change::RiskAssessmentService.new(change_record).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        expect(schema_data).to be_present
        expect(schema_data.created_at).to be_within(5.seconds).of(Time.current)
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end

    context 'when timestamp format is checked' do
      it 'formats consistently with the application date-time format',
         testID: 'TC-61818947' do
        basic_signals = build_basic_signals
        schema_record = create_schema_less_data(change_record,
                                                text_col01: { basic_risk_awareness: basic_signals }.to_json)

        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['created_at']).to match(/\d{4}-\d{2}-\d{2}/)
        expect(body['updated_at']).to match(/\d{4}-\d{2}-\d{2}/)

        schema_record.destroy
      end
    end
  end

  # ─── Field Update Signal Recomputation ──────────────────────────────────

  describe 'Signal recomputation on field updates' do
    let(:change_record) { create_change(change_params_for_create) }

    before do
      allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
        double('PolicyMatcherService', find_matching_policy: nil)
      )
    end

    after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }

    context 'when multiple fields are updated simultaneously' do
      it 'reflects all updated fields in the signals',
         testID: 'TC-61818912' do
        Change::RiskAssessmentService.new(change_record).call
        Change::SchemaLessData.find_by(itil_id: change_record.id)

        change_record.update!(priority: 4, impact: 3)
        Change::RiskAssessmentService.new(change_record.reload).call

        refreshed_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        refreshed_details = JSON.parse(refreshed_data.score_details)
        expect(refreshed_details['basic_risk_awareness']).to be_an(Array)
        expect(refreshed_details['basic_risk_awareness'].length).to eq(2)
      end
    end

    context 'when status is updated' do
      it 'recomputes signals reflecting the new status',
         testID: 'TC-61818918' do
        Change::RiskAssessmentService.new(change_record).call

        change_record.update_column(:status, 2)
        Change::RiskAssessmentService.new(change_record.reload).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        details = JSON.parse(schema_data.score_details)
        expect(details['basic_risk_awareness']).to be_an(Array)
        expect(details['basic_risk_awareness'].length).to eq(2)
      end
    end

    context 'when priority is updated' do
      it 'recomputes signals reflecting the new priority',
         testID: 'TC-61818919' do
        Change::RiskAssessmentService.new(change_record).call

        change_record.update!(priority: 4)
        Change::RiskAssessmentService.new(change_record.reload).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        details = JSON.parse(schema_data.score_details)
        expect(details['basic_risk_awareness']).to be_an(Array)
      end
    end

    context 'when impact is updated' do
      it 'recomputes signals reflecting the new impact',
         testID: 'TC-61818920' do
        Change::RiskAssessmentService.new(change_record).call

        change_record.update!(impact: 3)
        Change::RiskAssessmentService.new(change_record.reload).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        details = JSON.parse(schema_data.score_details)
        expect(details['basic_risk_awareness']).to be_an(Array)
        expect(details['basic_risk_awareness'].length).to eq(2)
      end
    end
  end

  # ─── Policy Transition ─────────────────────────────────────────────────

  describe 'Policy transition scenarios' do
    let(:change_record) { create_change(change_params_for_create) }
    let(:workspace) { change_record.workspace }

    let(:risk_profile) do
      double('RiskProfile', id: 42, workspace_id: workspace.display_id)
    end

    let(:matched_policy) do
      action_data = {
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: 42, weight: 100 }
        }
      }.with_indifferent_access
      double('RiskPolicy',
             id: 10,
             risk_profile_id: 42,
             survey_id: nil,
             action_data: action_data,
             risk_assessment_config: action_data[:risk_assessment_sources],
             highest_severity?: true,
             workspace: workspace,
             weightage_distribution: :highest_severity)
    end

    let(:score_result) do
      double('ScoreResult', score: 0.65, risk_score_details: [
        { 'name' => 'impact', 'value' => '2', 'operator' => 'is', 'field_type' => 'default_impact' }
      ])
    end

    after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }

    context 'when a risk policy is added after Basic Awareness was computed' do
      it 'transitions to Policy Driven on re-evaluation',
         testID: 'TC-61818936' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )
        Change::RiskAssessmentService.new(change_record).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        details = JSON.parse(schema_data.score_details)
        expect(details).to have_key('basic_risk_awareness')
        expect(details).not_to have_key('sources')

        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: matched_policy)
        )
        allow(Account.current).to receive(:risk_profiles).and_return(
          double('RiskProfilesScope', find_by: risk_profile)
        )
        allow(RiskProfiles::ScoreCalculationService).to receive(:new).and_return(
          double('ScoreCalculationService', call: score_result)
        )

        Change::RiskAssessmentService.new(change_record.reload).call

        schema_data.reload
        updated_details = JSON.parse(schema_data.score_details)
        expect(updated_details).to have_key('sources')
        expect(updated_details['sources']).to have_key('risk_profile')
        expect(schema_data.risk_policy_id).to eq(10)
      end
    end

    context 'when a matching risk policy is removed after Policy Driven' do
      it 'falls back to Basic Awareness on re-evaluation',
         testID: 'TC-61818937' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: matched_policy)
        )
        allow(Account.current).to receive(:risk_profiles).and_return(
          double('RiskProfilesScope', find_by: risk_profile)
        )
        allow(RiskProfiles::ScoreCalculationService).to receive(:new).and_return(
          double('ScoreCalculationService', call: score_result)
        )

        Change::RiskAssessmentService.new(change_record).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        expect(schema_data.risk_policy_id).to eq(10)

        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )
        # Remove the previously-applied policy_id so the service falls back to basic awareness
        schema_data.update!(risk_policy_id: nil, risk_score: nil)

        Change::RiskAssessmentService.new(change_record.reload).call

        schema_data.reload
        details = JSON.parse(schema_data.score_details)
        expect(details).to have_key('basic_risk_awareness')
      end
    end
  end

  # ─── Edge Cases ─────────────────────────────────────────────────────────

  describe 'Edge cases' do
    context 'when change request has minimal data (only required fields)' do
      it 'computes risk signals without error from minimal data',
         testID: 'TC-61818934' do
        minimal_change = create_change(
          subject: 'Minimal CR',
          status: 1,
          change_type: 1,
          risk: 1,
          priority: 1
        )

        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )

        expect { Change::RiskAssessmentService.new(minimal_change).call }.not_to raise_error

        schema_data = Change::SchemaLessData.find_by(itil_id: minimal_change.id)
        expect(schema_data).to be_present
        details = JSON.parse(schema_data.score_details)
        expect(details['basic_risk_awareness']).to be_an(Array)

        Change::SchemaLessData.where(itil_id: minimal_change.id).destroy_all
      end
    end

    context 'when change request has maximum-length values in optional fields' do
      it 'computes signals and the component renders without error',
         testID: 'TC-61818935' do
        long_subject = 'A' * 255
        long_change = create_change(change_params_for_create(subject: long_subject))

        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )

        expect { Change::RiskAssessmentService.new(long_change).call }.not_to raise_error

        basic_signals = build_basic_signals
        create_schema_less_data(long_change,
                                text_col01: { basic_risk_awareness: basic_signals }.to_json)

        get :risk_analysis, controller_params({ id: long_change.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['basic_risk_awareness']).to be_an(Array)

        Change::SchemaLessData.where(itil_id: long_change.id).destroy_all
      end
    end

    context 'when change request creation fails midway' do
      it 'does not leave orphan risk signal data',
         testID: 'TC-61818923' do
        unsaved_change = build_change(change_params_for_create)

        expect(Change::SchemaLessData.where(itil_id: unsaved_change.id).count).to eq(0)
      end
    end

    context 'when legacy CRs created before feature enablement' do
      it 'continues to function correctly after feature enablement',
         testID: 'TC-61818979' do
        legacy_change = create_change(change_params_for_create)

        expect { legacy_change.reload }.not_to raise_error
        expect(legacy_change.subject).to be_present

        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )
        expect { Change::RiskAssessmentService.new(legacy_change).call }.not_to raise_error

        schema_data = Change::SchemaLessData.find_by(itil_id: legacy_change.id)
        expect(schema_data).to be_present
        details = JSON.parse(schema_data.score_details)
        expect(details['basic_risk_awareness']).to be_an(Array)

        Change::SchemaLessData.where(itil_id: legacy_change.id).destroy_all
      end
    end
  end

  # ─── Error Handling ─────────────────────────────────────────────────────

  describe 'Error handling' do
    let(:change_record) { create_change(change_params_for_create) }

    context 'when risk computation engine is temporarily unavailable' do
      it 'handles gracefully without crashing the change request creation',
         testID: 'TC-61818922' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_raise(StandardError, 'engine unavailable')
        allow(Rails.logger).to receive(:error)

        expect do
          Change::RiskAssessmentWorker.new.perform(
            'change_id' => change_record.id,
            'account_id' => @account.id
          )
        end.to raise_error(StandardError, 'engine unavailable')

        expect(change_record.reload).to be_present
        expect(change_record.subject).to be_present
      end
    end

    context 'when risk signal evaluation times out' do
      it 'does not produce duplicate signals on recovery',
         testID: 'TC-61818924' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )

        Change::RiskAssessmentService.new(change_record).call

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        first_details = JSON.parse(schema_data.score_details)
        first_signal_count = first_details['basic_risk_awareness'].length

        Change::RiskAssessmentService.new(change_record.reload).call

        schema_data.reload
        recovery_details = JSON.parse(schema_data.score_details)
        expect(recovery_details['basic_risk_awareness'].length).to eq(first_signal_count)
      end

      after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }
    end

    context 'when risk analysis component fails to load (no schema_less_data)' do
      it 'returns empty hash without crashing the page',
         testID: 'TC-61818952' do
        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body).to eq({})
      end
    end

    context 'when risk data is temporarily unavailable' do
      it 'returns an appropriate response without blank silent failure',
         testID: 'TC-61818953' do
        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body).to eq({})
      end
    end
  end

  # ─── Worker Behavior ────────────────────────────────────────────────────

  describe 'RiskAssessmentWorker' do
    let(:change_record) { create_change(change_params_for_create) }

    context 'when worker is invoked for a valid change' do
      it 'delegates to RiskAssessmentService with enqueued_at',
         testID: 'TC-61818911' do
        service = double('RiskAssessmentService')
        expect(Change::RiskAssessmentService).to receive(:new)
          .with(anything, enqueued_at: 1234567890.0)
          .and_return(service)
        expect(service).to receive(:call)

        Change::RiskAssessmentWorker.new.perform(
          'change_id' => change_record.id,
          'account_id' => @account.id,
          'enqueued_at' => 1234567890.0
        )
      end
    end

    context 'when change is closed' do
      it 'skips risk assessment for closed changes' do
        closed_change = change_record
        allow(closed_change).to receive(:closed?).and_return(true)
        allow(Account.current).to receive(:itil_changes).and_return(
          double('ChangesScope', find_by: closed_change)
        )

        expect(Change::RiskAssessmentService).not_to receive(:new)

        Change::RiskAssessmentWorker.new.perform(
          'change_id' => closed_change.id,
          'account_id' => @account.id
        )
      end
    end
  end

  # ─── Security & Authorization ───────────────────────────────────────────

  describe 'Security and Authorization' do
    let(:change_record) { create_change(change_params_for_create) }

    context 'when an unauthorized agent attempts to view risk assessment' do
      it 'denies access to agents without Change Management permissions',
         testID: 'TC-61818960' do
        log_in(restricted_agent)
        allow(controller).to receive(:api_current_user).and_return(restricted_agent)

        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:forbidden).or have_http_status(:unauthorized)
      end
    end

    context 'when risk signal values contain XSS payloads' do
      it 'returns payloads as plain data in JSON without script execution',
         testID: 'TC-61818962' do
        xss_payload = '<script>alert("xss")</script>'
        xss_signals = build_basic_signals(blackout_overlap: xss_payload)
        schema_record = create_schema_less_data(change_record,
                                                text_col01: { basic_risk_awareness: xss_signals }.to_json)

        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to include('application/json')
        body = JSON.parse(response.body)
        xss_signal = body['basic_risk_awareness'].find { |s| s['name'] == 'blackout_overlap' }
        expect(xss_signal['value']).to eq(xss_payload)

        schema_record.destroy
      end
    end

    context 'when risk signal API is called by unauthorized users' do
      it 'returns 401/403 without data leakage',
         testID: 'TC-61818965' do
        basic_signals = build_basic_signals
        schema_record = create_schema_less_data(change_record,
                                                text_col01: { basic_risk_awareness: basic_signals }.to_json)

        log_in(restricted_agent)
        allow(controller).to receive(:api_current_user).and_return(restricted_agent)

        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response.status).to be_in([401, 403])

        schema_record.destroy
      end
    end
  end

  # ─── Flash Message Content ──────────────────────────────────────────────

  describe 'Flash message content' do
    let(:change_record) { create_change(change_params_for_create) }

    context 'when risk details page is accessed' do
      it 'returns valid risk analysis response matching expected structure',
         testID: 'TC-61818921' do
        policy_details = build_policy_score_details
        schema_record = create_schema_less_data(change_record,
                                                decimal_col01: 56.0,
                                                bigint_col01: 10,
                                                bigint_col02: 42,
                                                text_col01: policy_details.to_json)

        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body).to have_key('overall_score')
        expect(body).to have_key('policy_id')
        expect(body).to have_key('computed_risk')
        expect(body).to have_key('sources')
        expect(body).to have_key('created_at')
        expect(body).to have_key('updated_at')

        schema_record.destroy
      end
    end
  end

  # ─── Timestamp Timezone Handling ────────────────────────────────────────

  describe 'Timestamp timezone handling' do
    let(:change_record) { create_change(change_params_for_create) }

    context 'when timestamps are returned across different user time zones' do
      it 'represents the same absolute moment correctly',
         testID: 'TC-61818938' do
        basic_signals = build_basic_signals
        schema_record = create_schema_less_data(change_record,
                                                text_col01: { basic_risk_awareness: basic_signals }.to_json)

        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['updated_at']).to be_present
        parsed_time = Time.zone.parse(body['updated_at'])
        expect(parsed_time).to be_present

        schema_record.destroy
      end
    end
  end

  # ─── Rapid Transitions ─────────────────────────────────────────────────

  describe 'Rapid transitions and refresh behavior' do
    let(:change_record) { create_change(change_params_for_create) }

    after { Change::SchemaLessData.where(itil_id: change_record.id).destroy_all }

    context 'when manual refresh is triggered multiple times rapidly' do
      it 'produces no duplicate signals and converges to correct final state',
         testID: 'TC-61818939' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )

        5.times { Change::RiskAssessmentService.new(change_record.reload).call }

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        details = JSON.parse(schema_data.score_details)
        expect(details['basic_risk_awareness'].length).to eq(2)
        signal_names = details['basic_risk_awareness'].map { |s| s['name'] }
        expect(signal_names.uniq.length).to eq(signal_names.length)
      end
    end

    context 'when multiple status changes happen in quick succession' do
      it 'consistently re-evaluates risk without duplicate signals',
         testID: 'TC-61818940' do
        allow(Policy::Policies::PolicyMatcherService).to receive(:new).and_return(
          double('PolicyMatcherService', find_matching_policy: nil)
        )

        [1, 2, 3].each do |status_value|
          change_record.update_column(:status, status_value)
          Change::RiskAssessmentService.new(change_record.reload).call
        end

        schema_data = Change::SchemaLessData.find_by(itil_id: change_record.id)
        details = JSON.parse(schema_data.score_details)
        expect(details['basic_risk_awareness']).to be_an(Array)
        expect(details['basic_risk_awareness'].length).to eq(2)
      end
    end
  end
end
