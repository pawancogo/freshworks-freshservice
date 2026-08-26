# frozen_string_literal: true

require_relative '../../spec_helper'

module Csat
  RSpec.describe SurveyTriggersController, type: :controller, v2_controller: true do
    routes { Csat::Engine.routes }
    include SurveyServHelper

    def wrap_cname(params)
      { survey_trigger: params }
    end

    let(:user) { add_test_agent(@account) }

    let(:survey_trigger_params) do
      {
        name: Faker::Lorem.word,
        trigger_type: SurveyTrigger.trigger_types['transactional'],
        workspace_id: Workspace.primary_workspace_display_id,
        survey_id: Faker::Lorem.word,
        channels: [
          {
            id: Faker::Lorem.word,
            type: Constants::ALLOWED_CHANNEL_TYPES.sample
          }
        ],
        survey: {
          name: Faker::Lorem.sentence(word_count: 3),
          state: %w[DRAFT ACTIVE].sample,
          api_name: Faker::Lorem.word,
          workspace_id: "#{@primary_workspace.display_id}"
        },
        event: {
          name: Faker::Lorem.word,
          from: Time.zone.now,
          to: Time.zone.now + 1.hour
        },
        condition_data: {
          all: [
            { name: 'responder_id', operator: 'is', value: Faker::Number.number(digits: 10) },
            { name: 'subject', operator: 'contains', value: Faker::Lorem.word },
            { name: 'group_id', operator: 'is', value: Faker::Number.number(digits: 10) }
          ],
          any: [
            { name: 'priority', operator: 'is', value: Faker::Lorem.word }
          ]
        },
        regulate: {
          count: Faker::Number.between(from: 1, to: Constants::MAX_REGULATION_COUNT),
          expiry: Faker::Number.between(from: 1, to: Constants::REGULATION_EXPIRY_LIMIT)
        },
        survey_link_expiry_in_days: Faker::Number.between(from: 1, to: 30),
        reminder_days: [1, 10],
        audience: %w[requester requester_for].sample(2)
      }
    end

    let(:account) { @account.make_current }

    let(:workspace) { Account.current.workspaces.primary_workspace }

    let(:schedule) do
      {
        'start_date' => Faker::Time.forward(days: 5).iso8601,
        'end_date' => Faker::Time.forward(days: 20).iso8601,
        'schedule_time' => '20:10',
        'frequency' => 'weeks',
        'interval' => '2',
        'day_list' => %w(MONDAY WEDNESDAY),
        'ends_after' => 10
      }
    end

    let(:scheduled_trigger) do
      FactoryBot.create(
        :csat_scheduled_trigger,
        account: account,
        workspace: workspace,
        user: user,
        created_by: user.id,
        updated_by: user.id,
        config: { 'schedule' => schedule }
      )
    end

    before(:each) do
      setup
      stub_private_api
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
      @agent.make_current
    end

    describe '# create' do
      let(:scheduled_trigger_params) do
        {
          name: Faker::Lorem.word,
          trigger_type: SurveyTrigger.trigger_types['scheduled'],
          workspace_id: Workspace.primary_workspace_display_id,
          survey_id: Faker::Lorem.word,
          channels: [
            {
              id: Faker::Lorem.word,
              type: Constants::ALLOWED_CHANNEL_TYPES.sample
            }
          ],
          survey: {
            name: Faker::Lorem.sentence(word_count: 3),
            state: %w[DRAFT ACTIVE].sample,
            api_name: Faker::Lorem.word,
            workspace_id: "#{@primary_workspace.display_id}"
          },
          event: 'custom',
          condition_data: {
            all: [
              { name: 'group_id', operator: 'is', value: Faker::Number.number(digits: 10) }
            ]
          },
          schedule: {
            interval: '12',
            frequency: 'months',
            start_date: Time.zone.now,
            schedule_time: '04:21',
            week_occurrence: 'last',
            day_list: 'WEDNESDAY',
            ends_after: 10,
            end_date: Time.zone.now + 2.years
          },
          survey_link_expiry_in_days: Faker::Number.between(from: 1, to: 30),
          reminder_days: [1, 10],
          audience: 'users'
        }
      end

      it 'should create a survey trigger successfully with all params' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        post(:create, construct_params(survey_trigger_params))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['survey_trigger']).to be_present
      end

      it 'should generate api_name for survey trigger' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        post(:create, construct_params(survey_trigger_params))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        survey_trigger = @account.survey_triggers.find(actual_response['survey_trigger']['id'])
        expect(survey_trigger.api_name).to be_present
        expect(survey_trigger.created_by).to be_present
        expect(survey_trigger.updated_by).to be_present
      end

      it 'should create a survey trigger with channel type as portal' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        survey_trigger_params[:channels][0][:type] = 'PORTAL'
        survey_trigger_params[:channels][0].delete(:id)
        post(:create, construct_params(survey_trigger_params))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['survey_trigger']).to be_present
      end

      it 'should not create a survey trigger with channel type as web_link if portal_content length exceeds 60' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        survey_trigger_params[:channels][0][:type] = 'PORTAL'
        survey_trigger_params[:channels][0].delete(:id)
        survey_trigger_params[:channels][0][:portal_content] = Faker::Lorem.characters(number: 61)
        post(:create, construct_params(survey_trigger_params))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should strip name before survey trigger creation' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        post(:create, construct_params(survey_trigger_params.merge(name: '      test     ')))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['survey_trigger']).to be_present
        expect(actual_response['survey_trigger']['name']).to be_eql('test')
      end

      it 'should create a scheduled survey trigger successfully with all params' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        post(:create, construct_params(scheduled_trigger_params))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['survey_trigger']).to be_present
        expect(parsed_response['survey_trigger']['position']).to be_nil
      end

      it 'should create a scheduled survey trigger successfully with frequency set as days' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        request_params = scheduled_trigger_params
        start_date = Faker::Time.forward(days: 5).iso8601
        request_params[:schedule] = { interval: '12', frequency: 'days', schedule_time: '04:21', start_date: start_date }
        post(:create, construct_params(request_params))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['survey_trigger']).to be_present
        expect(parsed_response['survey_trigger']['schedule']['frequency']).to eq('days')
        expect(parsed_response['survey_trigger']['schedule']['interval']).to eq('12')
        expect(parsed_response['survey_trigger']['schedule']['schedule_time']).to eq('04:21')
        expect(parsed_response['survey_trigger']['schedule']['start_date']).to eq(start_date)
      end

      it 'should create a survey trigger successfully with empty config' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        post(:create, construct_params(survey_trigger_params.except(:condition_data, :regulate, :survey_link_expiry_in_days, :reminder_days)))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['survey_trigger']).to be_present
      end

      it 'should create a scheduled trigger successfully with minimal config' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        post(:create, construct_params(scheduled_trigger_params.except(:condition_data, :regulate, :survey_link_expiry_in_days, :reminder_days)))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['survey_trigger']).to be_present
      end

      it 'should return 403 if scheduled trigger is being created in non-enterprise/pro account' do
        allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:starter])
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        post(:create, construct_params(scheduled_trigger_params.except(:condition_data, :regulate, :survey_link_expiry_in_days, :reminder_days)))
        expect(response).to have_http_status(403)
      end

      it 'should return 403 if scheduled trigger is being toggled on/off in non-enterprise/pro account' do
        allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:starter])
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: scheduled_trigger.id, survey_trigger: { active: false }))
        expect(response).to have_http_status(403)
      end

      it 'should create a survey trigger successfully with hash values in condition data' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        params = survey_trigger_params.deep_dup
        params[:condition_data] = { 'any': [{ 'name': 'responder_id', 'operator': 'is', 'value': { 'id': 1, 'value': 'test record 1'} }]}
        post(:create, construct_params(params))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['survey_trigger']).to be_present
      end

      context 'during create' do
        it 'enqueues the ChannelWorker' do
          params = survey_trigger_params.deep_dup
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything)
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          post(:create, construct_params(params.merge({ survey_link_expiry_in_days: nil, reminder_days: [] })))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'when channel_params has schedule_info with reminder_days only' do
        it 'enqueues ChannelWorker' do
          params = survey_trigger_params.deep_dup
          params.merge!({ survey_link_expiry_in_days: nil, reminder_days: [1, 10] })
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything)
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          post(:create, construct_params(params))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'when channel_params has schedule_info with both survey_link_expiry_in_days and reminder_days' do
        it 'enqueues SidekiqWorker' do
          params = survey_trigger_params.deep_dup
          params.merge!({ survey_link_expiry_in_days: 4, reminder_days: [1, 10] })
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything)
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          post(:create, construct_params(params))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end
      end

      context 'field validations' do
        it 'should not create a survey trigger without a mandatory field - name' do
          params = survey_trigger_params.deep_dup
          params.delete(:name)
          post :create, construct_params(params)
          expect_error_response(response, code: 'missing_field', field: 'name')
        end

        it 'should not create a survey trigger without a mandatory field - trigger_type' do
          params = survey_trigger_params.deep_dup
          post :create, construct_params(params.except(:trigger_type, :event))
          expect_error_response(response, code: 'missing_field', field: 'trigger_type')
        end

        it 'should not create a survey trigger with data type mismatch - survey_id' do
          params = survey_trigger_params.deep_dup
          params[:survey_id] = [Faker::Number.number(digits: 2)]
          post :create, construct_params(params)
          expect_error_response(response, code: 'datatype_mismatch', field: 'survey_id')
        end

        it 'should not create a survey trigger with limit mismatch - survey_link_expiry_in_days' do
          params = survey_trigger_params.deep_dup
          params[:survey_link_expiry_in_days] = 1000 # exceeds the limit
          post :create, construct_params(params)
          expect_error_response(response, code: 'invalid_value', field: 'survey_link_expiry_in_days')
        end

        it 'should not create a scheduled survey trigger with datatype_mismatch for events' do
          params = scheduled_trigger_params.deep_dup
          params[:event] = { name: 'impact', from: '1', to: '3' }
          post :create, construct_params(params)
          resp = JSON.parse(response.body)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          resp['errors'].eql?([{ 'field' => 'event', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field' }])
        end

        it 'should not create a scheduled survey trigger with datatype_mismatch for audience' do
          params = scheduled_trigger_params.deep_dup
          params[:audience] = ['requester']
          post :create, construct_params(params)
          resp = JSON.parse(response.body)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          resp['errors'].eql?([{ 'field' => 'audience', 'message' => 'The value provided is of type Array.It should be of type String', 'code' => 'datatype_mismatch' }])
        end

        it 'should not create a survey trigger with limit mismatch - regulate count' do
          params = survey_trigger_params.deep_dup
          params[:regulate][:count] = Constants::MAX_REGULATION_COUNT + 1
          post :create, construct_params(params)
          expect_error_response(response, code: 'invalid_value', field: 'regulate')
        end

        it 'should not create a survey trigger if duplicate name is given' do
          survey_trigger = FactoryBot.create(:csat_survey_trigger, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
          params = survey_trigger_params.merge(name: survey_trigger.name)
          post :create, construct_params(params)
          expect_error_response(response, code: 'duplicate_value', field: 'name', status: 409)
        end
      end
    end

    describe '#show' do
      let(:existing_survey_trigger) { FactoryBot.create(:csat_survey_trigger) }
      it 'renders the expected params' do
        get(:show, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id))
        expect(response).to have_http_status(:ok)
        actual_response = parse_response(response.body)
        actual_response.eql?(SurveyTriggerBlueprint.render_as_json(existing_survey_trigger, view: :private_show))
      end

      it 'renders the expected params if user is forgetten' do
        existing_survey_trigger.created_by = Time.now.to_i
        existing_survey_trigger.save(validate: false)
        get(:show, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id))
        expect(response).to have_http_status(:ok)
        actual_response = parse_response(response.body)
        actual_response.eql?(SurveyTriggerBlueprint.render_as_json(existing_survey_trigger, view: :private_show))
      end

      it 'renders error for invalid id' do
        get(:show, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id + Time.now.to_i))
        expect(response).to have_http_status(404)
      end
    end

    describe '#update' do
      let(:existing_survey_trigger) { FactoryBot.create(:csat_survey_trigger) }
      let(:update_params) do
        {
          name: Faker::Lorem.word,
          trigger_type: SurveyTrigger.trigger_types[:transactional],
          channels: [
            {
              id: Faker::Lorem.word,
              type: Constants::ALLOWED_CHANNEL_TYPES.sample
            }
          ],
          survey_link_expiry_in_days: Faker::Number.between(from: 1, to: 30),
          reminder_days: [1, 10]
        }
      end

      context 'successful update' do
        it 'updates the survey trigger with valid params' do
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id, survey_trigger: update_params))
          expect(response).to have_http_status(:ok)
          actual_response = parse_response(response.body)
          expect(actual_response['survey_trigger']).to be_present
          expect(existing_survey_trigger.reload.name).to eq(update_params[:name])
        end

        it 'updates the survey trigger with type as portal' do
          portal_content = Faker::Lorem.word
          update_params[:channels][0][:type] = 'PORTAL'
          update_params[:channels][0].delete(:id)
          update_params[:channels][0][:portal_content] = portal_content
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id, survey_trigger: update_params))
          expect(response).to have_http_status(:ok)
          actual_response = parse_response(response.body)
          expect(actual_response['survey_trigger']['channels'][0]['portal_content']).to eq(portal_content)
        end

        it 'updates the survey trigger without name in params' do
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id, survey_trigger: update_params.except(:name)))
          expect(response).to have_http_status(:ok)
          actual_response = parse_response(response.body)
          expect(actual_response['survey_trigger']).to be_present
          expect(existing_survey_trigger.reload.name).not_to eq(update_params[:name])
        end

        it 'updates the survey scheduled trigger to transactional trigger and verify position' do
          survey_trigger = FactoryBot.create(:csat_scheduled_trigger, event: 'month', audience: 'users', config: {'condition_data': {}})
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id, survey_trigger: update_params.merge({event: { 'name' => Faker::Lorem.word, 'from' => Time.zone.now, 'to' => Time.zone.now + 1.hour }, audience: %w[requester requested_for]})))
          expect(survey_trigger.reload.position).not_to be_nil
        end

        it 'updates the survey transactional trigger to scheduled trigger and verify position' do
          scheduled_params = { trigger_type: SurveyTrigger.trigger_types[:scheduled], event: 'month', audience: 'users' }
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id, survey_trigger: update_params.merge(scheduled_params)))
          expect(existing_survey_trigger.reload.position).to be_nil
        end

        it 'calls the delete_channel if deleted_channels are present' do
          params = update_params.deep_dup
          params[:channels] = [
            { id: Faker::Lorem.word, type: Constants::ALLOWED_CHANNEL_TYPES.sample, deleted: true },
            { id: Faker::Lorem.word, type: Constants::ALLOWED_CHANNEL_TYPES.sample }
          ]
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything).at_least(:once)
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).at_least(:once)
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id, survey_trigger: params))
          expect(response).to have_http_status(:ok)
        end
      end

      context 'subscription validation' do
        it 'throws 403 when updating transactional trigger to scheduled trigger if account is non-pro/enterprise' do
          allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:starter])
          scheduled_params = { trigger_type: SurveyTrigger.trigger_types[:scheduled], event: 'month', audience: 'users' }
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id, survey_trigger: update_params.merge(scheduled_params)))
          expect(response).to have_http_status(:forbidden)
        end

        it 'throws 403 when updating scheduled trigger if account is non-pro/enterprise' do
          allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:starter])
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: scheduled_trigger.id, survey_trigger: { name: Faker::Lorem.word, event: 'month', audience: 'users'}))
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'field validations' do
        it 'does not update without a mandatory field - name' do
          params = update_params.deep_dup
          params.update(name: '')
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id, survey_trigger: params))
          expect_error_response(response, code: 'invalid_value', field: 'name')
        end

        it 'does not update with data type mismatch - survey_link_expiry_in_days' do
          params = update_params.deep_dup
          params[:survey_link_expiry_in_days] = 1000
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id, survey_trigger: params))
          expect_error_response(response, code: 'invalid_value', field: 'survey_link_expiry_in_days')
        end

        it 'does not update with limit mismatch - regulate count' do
          params = update_params.deep_dup
          params[:regulate] = { count: Constants::MAX_REGULATION_COUNT + 1 }
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id, survey_trigger: params))
          expect_error_response(response, code: 'invalid_value', field: 'regulate')
        end

        it 'does not update when duplicate name is given' do
          survey_triggers = FactoryBot.create_list(:csat_survey_trigger, 2)
          existing_survey_trigger_name = survey_triggers.last.name
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_triggers.first.id, survey_trigger: { name: existing_survey_trigger_name }))
          expect_error_response(response, code: 'duplicate_value', field: 'name', status: 409)
        end
      end

      context 'when no updates on channel attributes' do
        it 'does not enqueue SidekiqWorker' do
          survey = existing_survey_trigger
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          expect(SidekiqWorker).not_to receive(:enqueue)
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey.id, survey_trigger: { name: "updated_#{Time.now.to_i}" }))
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when channel_params has schedule_info with both survey_link_expiry_in_days and reminder_days' do
        it 'enqueues SidekiqWorker' do
          params = update_params.deep_dup.merge({ survey_link_expiry_in_days: 4, reminder_days: [1, 10], trigger_type: SurveyTrigger.trigger_types['transactional'] })
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).at_least(:once)
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything).at_least(:once)
          put(:update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: existing_survey_trigger.id, survey_trigger: params))
          expect(response).to have_http_status(:ok)
        end
      end
    end

    describe '# index' do
      it 'should return survey triggers list' do
        FactoryBot.create(:csat_survey_trigger, created_by: @agent.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
        get :index, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return survey triggers list - if user is forgetten' do
        survey_trigger = FactoryBot.create(:csat_survey_trigger, created_by: @agent.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
        survey_trigger.created_by = Time.now.to_i
        survey_trigger.save(validate: false)
        get :index, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['survey_triggers'][0]['created_by_name']).to be_nil
      end

      it 'should return survey triggers list when filter is sent all' do
        FactoryBot.create(:csat_survey_trigger, created_by: @agent.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
        get :index, controller_params({ workspace_id: @primary_workspace.display_id, filter: Constants::ALL, max_trigger_limit: true })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['meta']['max_limit']).to be(10)
      end

      it 'should return survey triggers list when filter is sent all - redis max limit is set' do
        max_limit = 20
        survey_trigger_limit = Itil::RedisKeys::CSAT_SURVEY_TRIGGER_LIMIT % {account_id: Account.current.id}
        $redis_others.set(survey_trigger_limit, max_limit)
        FactoryBot.create(:csat_survey_trigger, created_by: @agent.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
        get :index, controller_params({ workspace_id: @primary_workspace.display_id, filter: Constants::ALL, max_trigger_limit: true })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['meta']['max_limit']).to eql(max_limit)
      end

      it 'should return survey triggers list and verify meta' do
        Workspace.primary_workspace.survey_triggers.destroy_all
        31.times do
          FactoryBot.create(:csat_survey_trigger, name: Faker::Lorem.words(number: 10).join(' '), created_by: @agent.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
        end
        get :index, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['survey_triggers'].length).to be_eql(30)
        expect(result['meta'].symbolize_keys).to be_eql({per_page: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page], page: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page], count: Workspace.primary_workspace.survey_triggers.count, has_next: true})
      end

      it 'should not surveys triggers list on failure - when invalid params sent' do
        get :index, controller_params({ workspace_id: @primary_workspace.display_id, invalid_param: Time.now.to_i })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      context '# filter' do
        context '# invalid - should not return survey triggers list' do
          it 'when invalid filter query hash params is sent ' do
            query_hash = [
              {
                'condition': 'invalid_condition_param',
                'operator': 'is_in',
                'value': ['e3ceebed-d6f9-45cb-8658-28d75c6a51f0']
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            match_json([bad_request_error_pattern('condition', :"It should be one of these values: '#{Constants::ALLOWED_FILTER_FIELDS.join(', ')}'")])
          end

          it 'when invalid filter query hash is sent ' do
            query_hash = [
              {
                'condition': 'invalid_condition_param',
                'operator': 'is_in',
                'value': ['e3ceebed-d6f9-45cb-8658-28d75c6a51f0']
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash })
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            match_json([bad_request_error_pattern('query_hash', :'Incorrect query hash format')])
          end

          it 'when invalid filter query hash data type sent ' do
            query_hash = {}
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash })
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            match_json([bad_request_error_pattern('query_hash', :'The value provided is of type key/value pair.It should be of type Array', code: 'datatype_mismatch')])
          end

          it 'when invalid filter query hash created_at condition data type invalid value sent ' do
            query_hash = [
              {
                'condition': 'created_at',
                'operator': 'is_in',
                'value': [Time.now.to_i]
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            match_json([bad_request_error_pattern('created_at', :"It should be in the 'Hash with valid dates, String' format")])
          end

          it 'when invalid filter query hash created_at condition data type invalid value sent ' do
            query_hash = [
              {
                'condition': 'created_at',
                'operator': 'is_in',
                'value': { 'from': 'invalid_date', 'to': 'invalid_date'}
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            match_json([bad_request_error_pattern('created_at', :"It should be in the 'Hash with valid dates, String' format")])
          end

          it 'when invalid filter query hash created_by condition data type invalid value sent ' do
            query_hash = [
              {
                'condition': 'trigger_created_by',
                'operator': 'is_in',
                'value': Time.now.to_i
              },
              {
                'condition': 'trigger_type',
                'operator': 'is_in',
                'value': Time.now.to_i
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            match_json([bad_request_error_pattern('trigger_created_by', :"It should be in the 'Array' format")])
          end

          it 'when invalid filter query hash trigger_type condition data type invalid value sent ' do
            query_hash = [
              {
                'condition': 'trigger_type',
                'operator': 'is_in',
                'value': [Time.now.to_i]
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            match_json([bad_request_error_pattern('trigger_type', :"It should be in the 'Integer' format")])
          end

          it 'when filter query hash survey_id condition data type invalid value sent ' do
            query_hash = [
              {
                'condition': 'survey_id',
                'operator': 'is_in',
                'value': Time.now.to_i
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            match_json([bad_request_error_pattern('survey_id', :"It should be in the 'Array' format")])
          end

          it 'when filter query hash name condition data type invalid value sent ' do
            query_hash = [
              {
                'condition': 'name',
                'operator': 'contains',
                'value': Time.now.to_i
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            match_json([bad_request_error_pattern('name', :"It should be in the 'String' format")])
          end

          it 'when filter query hash active condition data type invalid value sent ' do
            query_hash = [
              {
                'condition': 'active',
                'operator': 'contains',
                'value': [Time.now.to_i]
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            match_json([bad_request_error_pattern('active', :"It should be in the 'Boolean' format")])
          end
        end

        context '# valid' do
          it 'should return survey triggers list when created_by filter is applied for current user' do
            FactoryBot.create(:csat_survey_trigger, created_by: @agent.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
            query_hash = [
              {
                'condition': 'trigger_created_by',
                'operator': 'is_in',
                'value': [0]
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            result = JSON.parse(response.body)
            expect(result['survey_triggers'][0]['created_by_name']).to be_eql(@agent.deactivated_name)
          end

          it 'should return survey triggers list when active filter is applied' do
            FactoryBot.create(:csat_survey_trigger, created_by: @agent.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
            query_hash = [
              {
                'condition': 'active',
                'operator': 'is_in',
                'value': true
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            result = JSON.parse(response.body)
            expect(result['survey_triggers'][0]['active']).to be_truthy
          end

          it 'should return survey triggers list when created_by and trigger_type filter is applied' do
            FactoryBot.create(:csat_survey_trigger, created_by: user.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
            query_hash = [
              {
                'condition': 'trigger_created_by',
                'operator': 'is_in',
                'value': [0, user.id]
              },
              {
                'condition': 'trigger_type',
                'operator': 'is',
                'value': SurveyTrigger.trigger_types['transactional']
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            result = JSON.parse(response.body)
            expect(result['survey_triggers'][0]['created_by_name']).to be_eql(user.deactivated_name)
            expect(result['survey_triggers'][0]['trigger_type']).to be_eql(SurveyTrigger.trigger_types['transactional'])
          end

          it 'should return survey triggers list when created_at filter is applied within 1 hr' do
            FactoryBot.create(:csat_survey_trigger, created_by: @agent.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
            query_hash = [
              {
                'condition': 'created_at',
                'operator': 'is_greater_than',
                'value': '60'
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            result = JSON.parse(response.body)
            created_time_within = Time.zone.parse(result['survey_triggers'][0]['created_at'])
            expect(created_time_within >= (Time.zone.now - 1.hour)).to be true
          end

          it 'should return survey triggers list when created_at filter is applied today' do
            FactoryBot.create(:csat_survey_trigger, created_by: @agent.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
            query_hash = [
              {
                'condition': 'created_at',
                'operator': 'is_greater_than',
                'value': 'today'
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            result = JSON.parse(response.body)
            created_time_within = Time.zone.parse(result['survey_triggers'][0]['created_at'])
            expect(created_time_within >= (Time.zone.now - 1.hour)).to be true
          end

          it 'should return survey triggers list when created_at filter applied between selected time period' do
            survey_trigger = FactoryBot.create(:csat_survey_trigger, created_by: @agent.id, updated_by: @agent.id, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' })
            survey_trigger.created_at = 1.day.ago.iso8601
            survey_trigger.save
            query_hash = [
              {
                'condition': 'created_at',
                'operator': 'is_greater_than',
                'value': { 'from': 2.days.ago.iso8601, 'to': Time.zone.now.iso8601 }
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            result = JSON.parse(response.body)
            created_time_between = Time.zone.parse(result['survey_triggers'][0]['created_at'])
            expect(created_time_between).to be_between(2.days.ago.iso8601, Time.zone.now.iso8601)
          end

          it 'should not return survey triggers list when filter by trigger name does not match with the existing DB records' do
            FactoryBot.create_list(:csat_survey_trigger, 2) do |csat_survey_trigger|
              csat_survey_trigger.name = Faker::Name.name
              csat_survey_trigger.created_by = @agent.id
              csat_survey_trigger.updated_by = @agent.id
              csat_survey_trigger.save!
            end

            query_hash = [
              {
                'condition': 'name',
                'operator': 'contains',
                'value': Faker::Name.name
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            results = JSON.parse(response.body)
            expect(results['survey_triggers'].size).to eq(0)
            expect(results['meta']['count']).to eq(0)
          end

          it 'should return survey triggers list when filter by trigger name matches with the existing DB records' do
            trigger_name_to_match = Faker::Name.name
            names = [Faker::Name.name, trigger_name_to_match]

            FactoryBot.create_list(:csat_survey_trigger, names.length).each_with_index do |csat_survey_trigger, index|
              csat_survey_trigger.name = names[index]
              csat_survey_trigger.created_by = @agent.id
              csat_survey_trigger.updated_by = @agent.id
              csat_survey_trigger.save!
            end

            query_hash = [
              {
                'condition': 'name',
                'operator': 'contains',
                'value': trigger_name_to_match
              }
            ]
            get :index, controller_params({ workspace_id: @primary_workspace.display_id, query_hash: query_hash.to_json })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            results = JSON.parse(response.body)
            expect(results['survey_triggers'].size).to eq(1)
            expect(results['meta']['count']).to eq(1)
            expect(results['survey_triggers'][0]['name']).to be_eql(trigger_name_to_match)
          end

          it 'should list the active triggers first followed by the inactive triggers' do
            FactoryBot.create_list(:csat_survey_trigger, 3).each_with_index do |csat_survey_trigger, index|
              csat_survey_trigger.id = index + 1
              csat_survey_trigger.name = Faker::Name.name
              csat_survey_trigger.created_by = @agent.id
              csat_survey_trigger.updated_by = @agent.id
              csat_survey_trigger.save!
            end

            patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: 2, survey_trigger: { active: false }))
            original_wrapper = controller.class._wrapper_options
            controller.class.wrap_parameters false
            get :index, controller_params({ workspace_id: @primary_workspace.display_id })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            controller.class._wrapper_options = original_wrapper
            results = JSON.parse(response.body)
            expect(results['survey_triggers'].size).to eq(3)
            expect(results['meta']['count']).to eq(3)
            expect(results['survey_triggers'][0]['id']).to eq(1)
            expect(results['survey_triggers'][1]['id']).to eq(3)
            expect(results['survey_triggers'][2]['id']).to eq(2)
            expect(results['survey_triggers'][0]['active']).to eq(true)
            expect(results['survey_triggers'][1]['active']).to eq(true)
            expect(results['survey_triggers'][2]['active']).to eq(false)
          end
        end
      end
    end

    describe 'PATCH #quick_assign' do

      let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger) }

      context 'with valid params' do
        it 'only allows boolean values for active (true)' do
          patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id, survey_trigger: { active: true }))
          expect(response).to have_http_status(:ok)
          survey_trigger.reload
          expect(survey_trigger.active).to eq(true)
          expect(survey_trigger.position).not_to be_nil
        end

        it 'only allows boolean values for active (false)' do
          patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id, survey_trigger: { active: false }))
          expect(response).to have_http_status(:ok)
          survey_trigger.reload
          expect(survey_trigger.active).to eq(false)
          expect(survey_trigger.position).to be_nil
        end

        it 'deactivates survey_trigger successfully' do
          survey_trigger.update(active: 1) # Initially active
          patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id, survey_trigger: { active: false }))
          expect(response).to have_http_status(:ok)
          survey_trigger.reload
          expect(survey_trigger.active).to eq(false)
          expect(survey_trigger.position).to be_nil
        end

        it 'reactivates survey_trigger successfully' do
          survey_trigger.update(active: 0) # Initially inactive
          updated_position = Workspace.current.survey_triggers.active.maximum(:position).to_i + 1
          patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id, survey_trigger: { active: true }))
          expect(response).to have_http_status(:ok)
          survey_trigger.reload
          expect(survey_trigger.active).to eq(true)
          expect(survey_trigger.position).to eq(updated_position)
        end

        it 'reactivates schedule survey_trigger successfully and verify position' do
          survey_trigger = FactoryBot.create(:csat_scheduled_trigger, event: 'month', audience: 'users', config: {'condition_data': {}})
          survey_trigger.update(active: 0) # Initially inactive
          patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id, survey_trigger: { active: true }))
          expect(response).to have_http_status(:ok)
          survey_trigger.reload
          expect(survey_trigger.active).to eq(true)
          expect(survey_trigger.position).to be_nil
        end

        it 'reactivate should throw error if no active channel is present' do
          survey_trigger.update({ channels: [], active: 0 })
          patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id, survey_trigger: { active: true }))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect_error_response(response, code: 'active_channel_not_present', field: 'active')
        end
      end

      context 'with invalid params' do
        it 'does not allow non-boolean values for active' do
          patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id, survey_trigger: { active: 'invalid' }))
          expect_error_response(response, code: 'datatype_mismatch', field: 'active')
        end

        it 'renders error for invalid trigger id' do
          get(:show, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id + Time.now.to_i))
          expect(response).to have_http_status(404)
        end
      end

      context 'with no update when already active' do
        it 'does not update if already active' do
          survey_trigger.update(active: 1) # Already active
          expect do
            patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id, survey_trigger: { active: true }))
          end.not_to change { survey_trigger.reload.active }
          expect(response).to have_http_status(:ok)
        end
      end

      context 'with no update when already not active' do
        it 'does not update if already not active' do
          survey_trigger.update(active: 0) # Already active
          expect do
            patch(:quick_assign, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: survey_trigger.id, survey_trigger: { active: false }))
          end.not_to change { survey_trigger.reload.active }
          expect(response).to have_http_status(:ok)
        end
      end
    end

    describe 'PATCH #delete_channels' do

      let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger, survey_id: 'survey-123', channels: [{ 'id' => 'sc-1' }, { 'id' => 'sc-2' }]) }

      context 'with valid params' do
        it 'deletes channels and enqueues ChannelWorker' do
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything).at_least(:once)
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          patch(:delete_channels, construct_params(workspace_id: Workspace.primary_workspace_display_id, trigger_id: survey_trigger.id, survey_id: 'survey-124', channel_ids: %w(sc-1 sc-2) ))
          expect(response).to have_http_status(:accepted)
        end
      end

      context 'with invalid params' do
        it 'returns 404 if trigger_id is missing' do
          patch(:delete_channels, construct_params(workspace_id: Workspace.primary_workspace_display_id, survey_id: Faker::Lorem.word ))
          expect(response).to have_http_status(404)
        end

        it 'returns 400 if survey_id is missing' do
          patch(:delete_channels, construct_params(workspace_id: Workspace.primary_workspace_display_id, trigger_id: survey_trigger.id, channel_ids: %w(sc-1 sc-2) ))
          expect_error_response(response, code: 'invalid_value', field: 'survey_id')
        end

        it 'returns 400 if channel_ids is missing' do
          patch(:delete_channels, construct_params(workspace_id: Workspace.primary_workspace_display_id, trigger_id: survey_trigger.id, survey_id: Faker::Lorem.word ))
          expect_error_response(response, code: 'missing_field', field: 'channel_ids')
        end

        it 'returns 400 when channel_ids is not an array' do
          patch(:delete_channels, construct_params(workspace_id: Workspace.primary_workspace_display_id, trigger_id: survey_trigger.id, survey_id: 'survey-123', channel_ids: 'not-an-array' ))
          expect_error_response(response, code: 'invalid_field', field: 'channel_ids')
        end

        it 'returns 400 when survey_id matches the trigger survey_id' do
          patch(:delete_channels, construct_params(workspace_id: Workspace.primary_workspace_display_id, trigger_id: survey_trigger.id, survey_id: 'survey-123', channel_ids: %w(sc-1 sc-2) ))
          expect_error_response(response, code: 'invalid_value', field: 'survey_id')
        end
      end
    end

    describe 'PATCH #reorder' do
      it 'should not reorder triggers with blank reorderlist' do
        patch(:reorder, construct_params(workspace_id: Workspace.primary_workspace_display_id, reorderlist: ({})))
        expect_error_response(response, code: 'invalid_value', field: 'reorderlist')
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should reorder triggers with valid reorderlist' do
        patch(:reorder, construct_params(workspace_id: Workspace.primary_workspace_display_id, reorderlist: ({ rand((1..3)).to_s => rand((7..9)) })))
        expect(response).to have_http_status(204)
      end

      it 'reorder triggers with same position' do
        FactoryBot.create_list(:csat_survey_trigger, 5).each_with_index do |csat_survey_trigger, index|
          csat_survey_trigger.id = index + 1
          csat_survey_trigger.name = Faker::Name.name
          csat_survey_trigger.created_by = @agent.id
          csat_survey_trigger.updated_by = @agent.id
          csat_survey_trigger.save!
        end
        patch(:reorder, construct_params(workspace_id: Workspace.primary_workspace_display_id, reorderlist: ({ "1": 4, "2": 2, "3": 3, "4": 1, "5": 5 }), initial_items_position: ({ "1": 2, "2": 3, "3": 4, "4": 1, "5": 5 })))
        expect(response).to have_http_status(204)
      end

      it 'should render the trigger list in the same order after the reorder is done' do
        FactoryBot.create_list(:csat_survey_trigger, 5).each_with_index do |csat_survey_trigger, index|
          csat_survey_trigger.id = index + 1
          csat_survey_trigger.name = Faker::Name.name
          csat_survey_trigger.created_by = @agent.id
          csat_survey_trigger.updated_by = @agent.id
          csat_survey_trigger.save!
        end

        patch(:reorder, construct_params(workspace_id: Workspace.primary_workspace_display_id, reorderlist: ({ "1": 3, "2": 1, "3": 2 }), initial_items_position: ({"1": 1, "2": 2, "3": 3})))
        original_wrapper = controller.class._wrapper_options
        controller.class.wrap_parameters false
        get :index, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        controller.class._wrapper_options = original_wrapper
        results = JSON.parse(response.body)
        expect(results['survey_triggers'].size).to eq(5)
        expect(results['meta']['count']).to eq(5)
        expect(results['survey_triggers'][0]['id']).to eq(2)
        expect(results['survey_triggers'][1]['id']).to eq(3)
        expect(results['survey_triggers'][2]['id']).to eq(1)

        expect(results['survey_triggers'][3]['position']).to eq(4)
        expect(results['survey_triggers'][4]['position']).to eq(5)
      end
    end

    describe '#privilege' do
    let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger) }

    context 'when user has view_triggers privilege' do
      before { setup_restricted_user(%w[create_triggers edit_triggers delete_triggers]) }

      it 'allows access to #index' do
        FactoryBot.create_list(:csat_survey_trigger, 5)
        get :index, controller_params(workspace_id: @primary_workspace.display_id)
        expect(response).to have_http_status(:ok)
      end

      it 'allows access to #show' do
        get :show, controller_params(id: survey_trigger.id, workspace_id: @primary_workspace.display_id)
        expect(response).to have_http_status(:ok)
      end
    end

    context 'global workspace' do
      it 'allows access to #index for global workspace when user has only primary workspace access' do
        test_role = create_role(privilege_list: %w[:view_triggers])
        user = add_test_esm_agent(@account, role: test_role.id)
        log_in(user)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
        FactoryBot.create_list(:csat_survey_trigger, 5)
        get :index, controller_params(workspace_id: @account.global_workspace_from_cache.display_id)
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when user does not have view_triggers privilege' do
      before { setup_restricted_user(%w[view_triggers]) }

      it 'denies access to #index' do
        get :index, controller_params(workspace_id: @primary_workspace.display_id)
        expect(response).to have_http_status(:forbidden)
      end

      it 'denies access to #show' do
        get :show, controller_params(id: survey_trigger.id, workspace_id: @primary_workspace.display_id)
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when user has create_triggers privilege' do
      before { setup_restricted_user(%w[edit_triggers delete_triggers]) }

      it 'allows access to #create' do
        post(:create, construct_params(survey_trigger_params))
        expect(response).to have_http_status(:created)
      end
    end

    context 'when user does not have create_triggers privilege' do
      before { setup_restricted_user(%w[create_triggers]) }

      it 'denies access to #create' do
        post(:create, construct_params(survey_trigger_params))
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when user has edit_triggers privilege' do
      before { setup_restricted_user(%w[create_triggers delete_triggers]) }

      it 'allows access to #update' do
        put :update, construct_params(workspace_id: @primary_workspace.display_id, id: survey_trigger.id, name: Faker::Lorem.word)
        expect(response).to have_http_status(:ok)
      end

      it 'allows access to #quick_assign' do
        patch :quick_assign, construct_params(workspace_id: @primary_workspace.display_id, id: survey_trigger.id, survey_trigger: { active: true })
        expect(response).to have_http_status(:ok)
      end

      it 'allows access to #delete_channels' do
        patch :delete_channels, construct_params(workspace_id: @primary_workspace.display_id, trigger_id: survey_trigger.id, survey_id: 'survey-124', channel_ids: %w(sc-1 sc-2))
        expect(response).to have_http_status(:accepted)
      end

      it 'allows access to #reorder' do
        patch :reorder, construct_params(workspace_id: @primary_workspace.display_id, reorderlist: ({ rand((1..3)).to_s => rand((7..9)) }))
        expect(response).to have_http_status(:no_content)
      end
    end

    context 'when user does not have edit_triggers privilege' do
      before { setup_restricted_user(%w[edit_triggers]) }

      it 'denies access to #update' do
        put :update, construct_params(workspace_id: @primary_workspace.display_id, id: survey_trigger.id, name: Faker::Lorem.word)
        expect(response).to have_http_status(:forbidden)
      end

      it 'denies access to #quick_assign' do
        patch :quick_assign, construct_params(workspace_id: @primary_workspace.display_id, id: survey_trigger.id, survey_trigger: { active: true })
        expect(response).to have_http_status(:forbidden)
      end

      it 'denies access to #delete_channels' do
        patch :delete_channels, construct_params(workspace_id: @primary_workspace.display_id, trigger_id: survey_trigger.id, survey_id: 'survey-124', channel_ids: %w(sc-1 sc-2))
        expect(response).to have_http_status(:forbidden)
      end

      it 'denies access to #reorder' do
        patch :reorder, construct_params(workspace_id: @primary_workspace.display_id, reorderlist: ({ rand((1..3)).to_s => rand((7..9)) }))
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when user has delete_triggers privilege' do
      before { setup_restricted_user(%w[create_triggers edit_triggers]) }

      it 'allows access to #destroy' do
        delete :destroy, params: { id: survey_trigger.id, workspace_id: @primary_workspace.display_id }
        expect(response).to have_http_status(:no_content)
      end
    end

    context 'when user does not have delete_triggers privilege' do
      before { setup_restricted_user(%w[delete_triggers]) }

      it 'denies access to #destroy' do
        delete :destroy, params: { id: survey_trigger.id, workspace_id: @primary_workspace.display_id }
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

    describe '# account destroy flow' do
      it 'cleanup verify' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return('')
        mock_response = Faraday::Response.new(status: 200, body: {})
        allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
        @temp = @account
        Account.reset_current
        create_test_account('survey-freshid', +"survey-Test-Account#{Time.now.to_i}")
        101.times { FactoryBot.create(:csat_survey_trigger) }
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          destroy_account(@account)
          expect(@account.survey_triggers.length).to be_eql(0)
        end
      ensure
        @account = @temp
        @account.make_current
      end
    end

    describe '# reply template' do
      it 'should load reply template for primary workspace' do
        get :reply_template, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(:ok)
      end

      it 'should load reply template for global workspace' do
        get :reply_template, controller_params({ workspace_id: @account.global_workspace_from_cache.display_id })
        expect(response).to have_http_status(:ok)
      end

      context 'when user does not have view_triggers privilege' do
        before { setup_restricted_user(%w[view_triggers]) }

        it 'denies access to #destroy' do
          get :reply_template, controller_params({ workspace_id: @primary_workspace.display_id })
          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    private

    def expect_error_response(response, code:, field:, status: 400)
      expect(response).to have_http_status(status)
      actual_response = parse_response(response.body)
      errors = actual_response['errors'].first
      expect(errors['code']).to eql(code)
      expect(errors['field']).to eql(field)
    end

  end
end
