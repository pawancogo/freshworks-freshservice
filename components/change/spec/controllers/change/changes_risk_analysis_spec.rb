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

  setup :activate_authlogic

  before do
    setup
    Sidekiq::Worker.clear_all
    log_in(change_access_agent)
    allow(controller).to receive(:api_current_user).and_return(change_access_agent)
    stub_private_api
  end

  def change_params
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
    }
  end

  describe '#risk_analysis' do
    let(:change_record) { create_change(change_params) }

    context 'when schema_less_data exists' do
      let(:score_details) do
        {
          sources: {
            risk_profile: {
              id: 42, weight: 70, score: 56.0,
              factors: [
                { 'name' => 'status', 'value' => '1', 'operator' => 'is', 'field_type' => 'default_status' }
              ]
            },
            survey: { id: 99, weight: 30, score: nil, factors: nil }
          },
          computed_risk: 3
        }
      end

      let!(:schema_record) do
        Change::SchemaLessData.create!(
          account_id: @account.id,
          workspace_id: change_record.workspace_id,
          itil_id: change_record.id,
          itil_type: 'Itil::Change',
          decimal_col01: 56.0,
          bigint_col01: 10,
          bigint_col02: 42,
          text_col01: score_details.to_json
        )
      end

      after { schema_record.destroy }

      it 'returns risk analysis data rendered via blueprint' do
        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['overall_score']).to eq('56.0')
        expect(body['policy_id']).to eq(10)
        expect(body['computed_risk']).to eq(3)
        expect(body['sources']['risk_profile']['weight']).to eq(70)
        expect(body['sources']['risk_profile']['factors'].length).to eq(1)
        expect(body['sources']['survey']['score']).to be_nil
        expect(body).to have_key('created_at')
        expect(body).to have_key('updated_at')
      end
    end

    context 'when schema_less_data has basic_risk_awareness signals' do
      let(:basic_signals) do
        [
          { 'name' => 'blackout_overlap', 'value' => false, 'operator' => 'is', 'field_type' => 'default_blackout_overlap', 'evaluate_on' => 'change' },
          { 'name' => 'window_breach', 'value' => nil, 'operator' => 'is', 'field_type' => 'default_window_breach', 'evaluate_on' => 'change' },
          { 'name' => 'approval_status', 'value' => 'not_requested', 'operator' => 'is', 'field_type' => 'default_approval_status', 'evaluate_on' => 'change' },
          { 'name' => 'no_linked_associations', 'value' => false, 'operator' => 'is', 'field_type' => 'default_no_linked_associations', 'evaluate_on' => 'change' }
        ]
      end

      let!(:schema_record) do
        Change::SchemaLessData.create!(
          account_id: @account.id,
          workspace_id: change_record.workspace_id,
          itil_id: change_record.id,
          itil_type: 'Itil::Change',
          text_col01: { basic_risk_awareness: basic_signals }.to_json
        )
      end

      after { schema_record.destroy }

      it 'returns basic risk awareness signals via blueprint' do
        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['basic_risk_awareness']).to be_an(Array)
        expect(body['basic_risk_awareness'].length).to eq(4)
        expect(body['basic_risk_awareness'].map { |s| s['name'] }).to match_array(
          %w[blackout_overlap window_breach approval_status no_linked_associations]
        )
        body['basic_risk_awareness'].each do |signal|
          expect(signal).to have_key('name')
          expect(signal).to have_key('value')
          expect(signal).to have_key('operator')
          expect(signal).to have_key('field_type')
          expect(signal).to have_key('evaluate_on')
        end
        expect(body['overall_score']).to be_nil
        expect(body['policy_id']).to be_nil
        expect(body['computed_risk']).to be_nil
      end
    end

    context 'when schema_less_data has both policy scores and basic awareness' do
      let(:combined_details) do
        {
          sources: {
            risk_profile: {
              id: 42, weight: 100, score: 75.0,
              factors: [
                { 'name' => 'priority', 'value' => '3', 'operator' => 'is', 'field_type' => 'default_priority' }
              ]
            }
          },
          computed_risk: 3,
          basic_risk_awareness: [
            { 'name' => 'blackout_overlap', 'value' => true, 'operator' => 'is', 'field_type' => 'default_blackout_overlap', 'evaluate_on' => 'change' }
          ]
        }
      end

      let!(:schema_record) do
        Change::SchemaLessData.create!(
          account_id: @account.id,
          workspace_id: change_record.workspace_id,
          itil_id: change_record.id,
          itil_type: 'Itil::Change',
          decimal_col01: 75.0,
          bigint_col01: 5,
          bigint_col02: 42,
          text_col01: combined_details.to_json
        )
      end

      after { schema_record.destroy }

      it 'returns both policy-driven and basic awareness data' do
        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['overall_score']).to eq('75.0')
        expect(body['policy_id']).to eq(5)
        expect(body['computed_risk']).to eq(3)
        expect(body['sources']['risk_profile']['weight']).to eq(100)
        expect(body['basic_risk_awareness']).to be_an(Array)
        expect(body['basic_risk_awareness'].length).to eq(1)
        expect(body['basic_risk_awareness'].first['name']).to eq('blackout_overlap')
        expect(body['basic_risk_awareness'].first['value']).to be true
      end
    end

    context 'when schema_less_data does not exist' do
      it 'returns empty hash response' do
        get :risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body).to eq({})
      end
    end
  end

  describe '#refresh_risk_analysis' do
    let(:change_record) { create_change(change_params) }

    it 'enqueues RiskAssessmentWorker and returns 202' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        Change::RiskAssessmentWorker,
        hash_including(
          change_id: change_record.id,
          account_id: @account.id,
          enqueued_at: change_record.updated_at.to_f,
          manually_triggered: true
        )
      )

      put :refresh_risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

      expect(response).to have_http_status(:accepted)
      expect(response.body).to be_empty
    end

    it 'passes the correct enqueued_at timestamp from the change' do
      change_record.touch
      change_record.reload

      expect(SidekiqWorker).to receive(:enqueue).with(
        Change::RiskAssessmentWorker,
        hash_including(enqueued_at: change_record.updated_at.to_f)
      )

      put :refresh_risk_analysis, controller_params({ id: change_record.display_id, type: 'CHANGE' })

      expect(response).to have_http_status(:accepted)
    end
  end
end
