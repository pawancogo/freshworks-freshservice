# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Channel::AiAgent::BaseController, type: :controller do
  routes { ServiceBot::Engine.routes }

  let(:account) { Account.current }
  let(:user) { create_dummy_customer }

  before do
    account.make_current
    User.current = user
    allow(Account).to receive(:current).and_return(account)
  end

  describe 'before_action filters' do
    describe '#check_chat_ai_agent_feature' do
      context 'when chat_ai_agent_studio feature is disabled' do
        before do
          allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
        end

        it 'returns forbidden status' do
          get :channels, format: :json
          expect(response).to have_http_status(:forbidden)
        end

        it 'returns error message' do
          get :channels, format: :json
          json_response = JSON.parse(response.body)
          expect(json_response['error']).to eq('Feature not enabled')
        end
      end

      context 'when chat_ai_agent_studio feature is enabled' do
        before do
          allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
          channels_config = instance_double(ServiceBot::AiAgent::ChannelsConfig, call: { channels: [] })
          allow(ServiceBot::AiAgent::ChannelsConfig).to receive(:new).and_return(channels_config)
        end

        it 'allows request to proceed' do
          get :channels, format: :json
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end

  describe 'GET #channels' do
    let(:channels_response) do
      {
        channels: [
          { type: 'support_portal', multi_instance: false, installed: true, instances: [] }
        ]
      }
    end

    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      channels_config = instance_double(ServiceBot::AiAgent::ChannelsConfig, call: channels_response)
      allow(ServiceBot::AiAgent::ChannelsConfig).to receive(:new).and_return(channels_config)
    end

    it 'returns ok status' do
      get :channels, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'returns channels data' do
      get :channels, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response['channels']).to be_an(Array)
      expect(json_response['channels'].size).to eq(1)
    end

    it 'returns channel with correct structure' do
      get :channels, format: :json
      json_response = JSON.parse(response.body)
      channel = json_response['channels'].first
      expect(channel['type']).to eq('support_portal')
      expect(channel['multi_instance']).to be false
      expect(channel['installed']).to be true
    end
  end

  describe 'GET #channel_instances' do
    let(:instances_response) do
      {
        instances: [
          { id: '29', name: 'Support Portal', display_name: 'Support', deployment: { status: 'not_configured' } }
        ]
      }
    end

    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      channels_config = instance_double(ServiceBot::AiAgent::ChannelsConfig)
      allow(channels_config).to receive(:channel_instances).with('support_portal').and_return(instances_response)
      allow(ServiceBot::AiAgent::ChannelsConfig).to receive(:new).and_return(channels_config)
    end

    it 'returns ok status' do
      get :channel_instances, params: { channel_type: 'support_portal' }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'returns instances data' do
      get :channel_instances, params: { channel_type: 'support_portal' }, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response['instances']).to be_an(Array)
    end

    it 'returns instance with correct structure' do
      get :channel_instances, params: { channel_type: 'support_portal' }, format: :json
      json_response = JSON.parse(response.body)
      instance = json_response['instances'].first
      expect(instance['id']).to eq('29')
      expect(instance['name']).to eq('Support Portal')
      expect(instance['display_name']).to eq('Support')
      expect(instance['deployment']['status']).to eq('not_configured')
    end
  end

  describe 'GET #users' do
    let(:users_response) do
      [
        { id: 1, name: 'John Doe', email: 'john@example.com', profile_url: 'avatar.png' }
      ]
    end

    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      user_search_service = instance_double(ServiceBot::AiAgent::Services::UserSearchService, call: users_response)
      allow(ServiceBot::AiAgent::Services::UserSearchService).to receive(:new).and_return(user_search_service)
    end

    it 'returns ok status' do
      get :users, params: { name: 'john' }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'returns users data' do
      get :users, params: { name: 'john' }, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response).to be_a(Hash)
      expect(json_response['users']).to be_an(Array)
      expect(json_response['users'].size).to eq(1)
    end

    it 'returns user with correct structure' do
      get :users, params: { name: 'john' }, format: :json
      json_response = JSON.parse(response.body)
      user_data = json_response['users'].first
      expect(user_data['id']).to eq(1)
      expect(user_data['name']).to eq('John Doe')
      expect(user_data['email']).to eq('john@example.com')
      expect(user_data['profile_url']).to eq('avatar.png')
    end

    context 'when search term is empty' do
      let(:empty_response) { [] }

      before do
        user_search_service = instance_double(ServiceBot::AiAgent::Services::UserSearchService, call: empty_response)
        allow(ServiceBot::AiAgent::Services::UserSearchService).to receive(:new).and_return(user_search_service)
      end

      it 'returns empty results' do
        get :users, params: { name: '' }, format: :json
        json_response = JSON.parse(response.body)
        expect(json_response).to eq({ 'users' => [] })
      end
    end

    context 'when feature is disabled' do
      before do
        allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      end

      it 'returns forbidden status' do
        get :users, params: { name: 'john' }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe 'GET #deployment_state' do
    let(:agent_external_id) { 123456 }

    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    end

    context 'when agent has active channel mappings' do
      let!(:ai_agent) do
        AiAgent.create!(
          account_id: account.id,
          agent_id: agent_external_id,
          name: 'Support Agent'
        )
      end

      before do
        AiAgentChannelMapping.create!(
          account_id: account.id,
          ai_agent_id: ai_agent.id,
          channel: :support_portal,
          channel_instance_id: 'portal-1',
          status: :active,
          additional_settings: {
            testing_mode: false,
            deployed_by: 42
          }
        )
      end

      it 'returns deployment aggregate payload' do
        get :deployment_state, params: { agent_id: agent_external_id }, format: :json

        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response['agent_id']).to eq(agent_external_id.to_s)
        expect(json_response['has_active_deployments']).to be(true)
        expect(json_response['active_deployments_count']).to eq(1)
        expect(json_response['active_channels']).to be_an(Array)
        expect(json_response['active_channels'].first['channel']).to eq('support_portal')
        expect(json_response['active_channels'].first['deployment_status']).to eq('deployed')
      end
    end

    context 'when agent has no active channel mappings' do
      let!(:ai_agent) do
        AiAgent.create!(
          account_id: account.id,
          agent_id: agent_external_id,
          name: 'Support Agent'
        )
      end

      it 'returns empty active channels' do
        get :deployment_state, params: { agent_id: agent_external_id }, format: :json

        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response['has_active_deployments']).to be(false)
        expect(json_response['active_deployments_count']).to eq(0)
        expect(json_response['active_channels']).to eq([])
      end
    end

    context 'when agent does not exist' do
      it 'returns empty deployment state' do
        get :deployment_state, params: { agent_id: 'missing-agent' }, format: :json

        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response['agent_id']).to eq('missing-agent')
        expect(json_response['has_active_deployments']).to be(false)
        expect(json_response['active_deployments_count']).to eq(0)
        expect(json_response['active_channels']).to eq([])
      end
    end
  end

  describe 'rescue_from handlers' do
    describe '#handle_bad_request' do
      it 'renders bad_request with exception message' do
        exception = ActionController::BadRequest.new('Unknown channel')
        allow(controller).to receive(:render)

        controller.send(:handle_bad_request, exception)

        expect(controller.instance_variable_get(:@response_data)).to eq({ error: 'Unknown channel' })
      end
    end

    describe '#handle_not_found' do
      it 'sets response_data with error message' do
        exception = ActiveRecord::RecordNotFound.new('Portal not found')
        allow(controller).to receive(:render)

        controller.send(:handle_not_found, exception)

        expect(controller.instance_variable_get(:@response_data)).to eq({ error: 'Resource not found' })
      end

      it 'renders with not_found status' do
        exception = ActiveRecord::RecordNotFound.new('Portal not found')
        expect(controller).to receive(:render).with(described_class::RESPONSE_TEMPLATE, status: :not_found)

        controller.send(:handle_not_found, exception)
      end

      it 'logs the exception message' do
        exception = ActiveRecord::RecordNotFound.new('Portal not found')
        allow(controller).to receive(:render)
        expect(Rails.logger).to receive(:warn).with('[AiAgentDeploy] RecordNotFound: Portal not found')

        controller.send(:handle_not_found, exception)
      end
    end

    describe '#handle_unhandled_error' do
      it 'sets response_data with generic error' do
        exception = StandardError.new('Something broke')
        allow(controller).to receive(:render)
        allow(Rails.logger).to receive(:error)

        controller.send(:handle_unhandled_error, exception)

        expect(controller.instance_variable_get(:@response_data)).to eq({ error: 'Request failed' })
      end

      it 'renders with internal_server_error status' do
        exception = StandardError.new('Something broke')
        allow(Rails.logger).to receive(:error)
        expect(controller).to receive(:render).with(described_class::RESPONSE_TEMPLATE, status: :internal_server_error)

        controller.send(:handle_unhandled_error, exception)
      end

      it 'logs the exception with backtrace' do
        exception = StandardError.new('Something broke')
        allow(controller).to receive(:render)
        expect(Rails.logger).to receive(:error).with(/\[AiAgentDeploy\] StandardError: Something broke/)

        controller.send(:handle_unhandled_error, exception)
      end

      it 'logs cleanly when exception backtrace is nil' do
        exception = StandardError.new('Something broke')
        allow(exception).to receive(:backtrace).and_return(nil)
        allow(controller).to receive(:render)
        expect(Rails.logger).to receive(:error).with(/\[AiAgentDeploy\] StandardError: Something broke/)

        controller.send(:handle_unhandled_error, exception)
      end
    end

    describe '#handle_record_invalid' do
      context 'when generic validation error' do
        let(:mapping) { AiAgentChannelMapping.new }

        before do
          mapping.errors.add(:base, 'Validation failed')
          allow(controller).to receive(:render)
          allow(Rails.logger).to receive(:warn)
        end

        it 'sets response_data with validation errors' do
          exception = ActiveRecord::RecordInvalid.new(mapping)

          controller.send(:handle_record_invalid, exception)

          response_data = controller.instance_variable_get(:@response_data)
          expect(response_data[:error]).to eq('Validation failed')
          expect(response_data[:errors]).to include('Validation failed')
        end

        it 'renders with unprocessable_entity status' do
          exception = ActiveRecord::RecordInvalid.new(mapping)
          expect(controller).to receive(:render).with(described_class::RESPONSE_TEMPLATE, status: :unprocessable_entity)

          controller.send(:handle_record_invalid, exception)
        end
      end

      context 'when channel_instance_already_deployed error' do
        let(:mapping) { AiAgentChannelMapping.new }

        before do
          mapping.errors.add(:base, :channel_instance_already_deployed,
                             message: 'Already deployed to this channel',
                             deployed_agent_id: '10',
                             deployed_agent_name: 'Other Agent')
          allow(controller).to receive(:render)
          allow(Rails.logger).to receive(:warn)
        end

        it 'handles channel_instance_already_deployed error with conflict status' do
          exception = ActiveRecord::RecordInvalid.new(mapping)

          controller.send(:handle_record_invalid, exception)

          response_data = controller.instance_variable_get(:@response_data)
          expect(response_data[:error]).to eq('Channel instance already deployed')
          expect(response_data[:deployed_agent][:id]).to eq('10')
          expect(response_data[:deployed_agent][:name]).to eq('Other Agent')
        end
      end
    end

    describe '#handle_channel_instance_already_deployed' do
      let(:mapping) { AiAgentChannelMapping.new }

      before do
        mapping.errors.add(:base, :channel_instance_already_deployed,
                           message: 'Already deployed to this channel',
                           deployed_agent_id: '10',
                           deployed_agent_name: 'Other Agent')
        allow(controller).to receive(:render)
        allow(Rails.logger).to receive(:warn)
      end

      it 'sets response_data with conflict error' do
        controller.send(:handle_channel_instance_already_deployed, mapping)

        response_data = controller.instance_variable_get(:@response_data)
        expect(response_data[:error]).to eq('Channel instance already deployed')
        expect(response_data[:message]).to eq('Already deployed to this channel')
        expect(response_data[:deployed_agent][:id]).to eq('10')
        expect(response_data[:deployed_agent][:name]).to eq('Other Agent')
      end

      it 'renders with conflict status' do
        expect(controller).to receive(:render).with(described_class::RESPONSE_TEMPLATE, status: :conflict)

        controller.send(:handle_channel_instance_already_deployed, mapping)
      end

      context 'when error message is blank' do
        before do
          mapping.errors.clear
          mapping.errors.add(:base, :channel_instance_already_deployed,
                             message: '',
                             deployed_agent_id: '10',
                             deployed_agent_name: 'Other Agent')
        end

        it 'uses default message' do
          controller.send(:handle_channel_instance_already_deployed, mapping)

          response_data = controller.instance_variable_get(:@response_data)
          expect(response_data[:message]).to eq('Another agent is already deployed to this channel instance')
        end
      end

      context 'when error options are nil' do
        before do
          mapping.errors.clear
          mapping.errors.add(:base, :channel_instance_already_deployed, message: 'Deployed')
        end

        it 'handles nil options gracefully' do
          controller.send(:handle_channel_instance_already_deployed, mapping)

          response_data = controller.instance_variable_get(:@response_data)
          expect(response_data[:deployed_agent][:id]).to be_nil
          expect(response_data[:deployed_agent][:name]).to be_nil
        end
      end

      context 'when matching channel-instance error is missing' do
        before do
          mapping.errors.clear
          mapping.errors.add(:base, 'Some other validation')
        end

        it 'falls back to default message and nil deployed_agent values' do
          controller.send(:handle_channel_instance_already_deployed, mapping)

          response_data = controller.instance_variable_get(:@response_data)
          expect(response_data[:message]).to eq('Another agent is already deployed to this channel instance')
          expect(response_data[:deployed_agent][:id]).to be_nil
          expect(response_data[:deployed_agent][:name]).to be_nil
        end
      end
    end
  end

  describe '#deploy_params' do
    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    end

    it 'permits expected parameters from channel' do
      params = {
        channel: 'support_portal',
        channel_instance_id: '29',
        testing_mode: true,
        agent_status: 'active',
        testing_group: { users: [1, 2, 3] }
      }

      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(params))
      controller.instance_variable_set(:@captured_channel, 'support_portal')

      permitted = controller.send(:deploy_params)
      expect(permitted[:channel]).to eq('support_portal')
      expect(permitted[:channel_instance_id]).to eq('29')
      expect(permitted[:testing_mode]).to be true
      expect(permitted[:agent_status]).to eq('active')
      expect(permitted[:testing_group][:users]).to eq([1, 2, 3])
    end

  end

  describe '#agent_id' do
    it 'returns agent_id from params' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(agent_id: '42'))
      expect(controller.send(:agent_id)).to eq('42')
    end

    it 'returns nil when agent_id is not present' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
      expect(controller.send(:agent_id)).to be_nil
    end
  end

  describe '#channel_instance_id' do
    context 'when instance_id is in params (from URL path)' do
      it 'returns instance_id via deploy_params' do
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(instance_id: '29')
        )
        expect(controller.send(:channel_instance_id)).to eq('29')
      end
    end

    context 'when channel_instance_id is in params (from request body)' do
      it 'returns channel_instance_id via deploy_params' do
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(channel_instance_id: '30')
        )
        expect(controller.send(:channel_instance_id)).to eq('30')
      end
    end

    context 'when both are present, instance_id takes precedence' do
      it 'returns instance_id' do
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(instance_id: '29', channel_instance_id: '30')
        )
        expect(controller.send(:channel_instance_id)).to eq('29')
      end
    end

    context 'when neither is present' do
      it 'returns nil' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
        expect(controller.send(:channel_instance_id)).to be_nil
      end
    end
  end

  describe '#channels_config' do
    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    end

    it 'creates a new ChannelsConfig instance' do
      config = instance_double(ServiceBot::AiAgent::ChannelsConfig, call: { channels: [] })
      expect(ServiceBot::AiAgent::ChannelsConfig).to receive(:new).once.and_return(config)
      get :channels, format: :json
    end
  end

  describe '#user_search_service' do
    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    end

    it 'creates UserSearchService with search_term and limit' do
      service = instance_double(ServiceBot::AiAgent::Services::UserSearchService, call: [])
      expect(ServiceBot::AiAgent::Services::UserSearchService).to receive(:new)
        .with(search_term: 'jane', limit: '5')
        .and_return(service)
      get :users, params: { name: 'jane', limit: '5' }, format: :json
    end
  end

  describe '#private_api_user_check?' do
    it 'returns true' do
      expect(controller.send(:private_api_user_check?)).to be true
    end
  end

  describe '#respond_with_payload' do
    it 'sets response_data with payload' do
      allow(controller).to receive(:render)
      controller.send(:respond_with_payload, { success: true })
      expect(controller.instance_variable_get(:@response_data)).to eq({ success: true })
    end

    it 'renders with default ok status' do
      expect(controller).to receive(:render).with(described_class::RESPONSE_TEMPLATE, status: :ok)
      controller.send(:respond_with_payload, { success: true })
    end

    it 'renders with custom status' do
      expect(controller).to receive(:render).with(described_class::RESPONSE_TEMPLATE, status: :created)
      controller.send(:respond_with_payload, { success: true }, status: :created)
    end
  end

  describe '#render_deploy_ok' do
    it 'sets response_data with hash when data is a Hash' do
      allow(controller).to receive(:render)
      controller.send(:render_deploy_ok, { success: true, data: 'test' })
      expect(controller.instance_variable_get(:@response_data)).to eq({ success: true, data: 'test' })
    end

    it 'wraps non-Hash data in a hash' do
      allow(controller).to receive(:render)
      controller.send(:render_deploy_ok, 'string response')
      expect(controller.instance_variable_get(:@response_data)).to eq({ data: 'string response' })
    end
  end

  describe '#render_error' do
    it 'sets response_data with error message' do
      allow(controller).to receive(:render)
      controller.send(:render_error, 'Test error message')
      expect(controller.instance_variable_get(:@response_data)).to eq({ error: 'Test error message' })
    end

    it 'calls render with default unprocessable_entity status' do
      expect(controller).to receive(:render).with(described_class::RESPONSE_TEMPLATE, status: :unprocessable_entity)
      controller.send(:render_error, 'Test error message')
    end

    it 'calls render with custom status' do
      expect(controller).to receive(:render).with(described_class::RESPONSE_TEMPLATE, status: :not_found)
      controller.send(:render_error, 'Not found error', :not_found)
    end
  end

  describe '#render_custom_errors' do
    it 'sets response_data with errors array' do
      allow(controller).to receive(:render)
      validator = OpenStruct.new(errors: OpenStruct.new(full_messages: ['Channel is invalid', 'Instance is required']))
      controller.send(:render_custom_errors, validator)
      expect(controller.instance_variable_get(:@response_data)).to eq({ errors: ['Channel is invalid', 'Instance is required'] })
    end

    it 'calls render with bad_request status' do
      validator = OpenStruct.new(errors: OpenStruct.new(full_messages: ['Error']))
      expect(controller).to receive(:render).with(described_class::RESPONSE_TEMPLATE, status: :bad_request)
      controller.send(:render_custom_errors, validator)
    end
  end

  describe '#render_custom_error' do
    it 'sets response_data using error attributes' do
      allow(controller).to receive(:render)
      error = instance_double('CustomError', message: 'boom', code: 'ERR_CODE', status: :unprocessable_entity)

      controller.send(:render_custom_error, error)

      expect(controller.instance_variable_get(:@response_data)).to eq(
        { error: 'boom', error_type: 'ERR_CODE', message: 'boom' }
      )
    end
  end

  describe '#validate_deploy_params' do
    it 'returns true when validator is valid' do
      validator = instance_double(ServiceBot::Validators::AiAgentDeployValidation, valid?: true)
      allow(ServiceBot::Validators::AiAgentDeployValidation).to receive(:new).and_return(validator)
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))

      result = controller.send(:validate_deploy_params)
      expect(result).to be_nil
    end

    it 'sets response_data and renders when validator is invalid' do
      errors_double = double(full_messages: ['Channel is required'])
      validator = instance_double(ServiceBot::Validators::AiAgentDeployValidation, valid?: false, errors: errors_double)
      allow(ServiceBot::Validators::AiAgentDeployValidation).to receive(:new).and_return(validator)
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
      allow(controller).to receive(:render)

      controller.send(:validate_deploy_params)
      expect(controller.instance_variable_get(:@response_data)).to eq({ errors: ['Channel is required'] })
    end
  end

  describe '#deploy_service_class' do
    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    end

    it 'resolves known channel class via constantize' do
      controller.instance_variable_set(:@captured_channel, 'support_portal')
      expect(controller.send(:deploy_service_class)).to eq(ServiceBot::AiAgent::Deploy::SupportPortal)
    end

    it 'raises ActionController::BadRequest for unknown channels' do
      controller.instance_variable_set(:@captured_channel, 'unknown_channel')

      expect do
        controller.send(:deploy_service_class)
      end.to raise_error(ActionController::BadRequest, 'Unknown channel: "unknown_channel"')
    end
  end

  describe 'deploy lifecycle actions' do
    let(:service_double) do
      instance_double(
        ServiceBot::AiAgent::Deploy::SupportPortal,
        save_draft: { ok: 'draft' },
        deploy: { ok: 'deploy' },
        update_deploy: { ok: 'update' },
        undeploy: { ok: 'undeploy' }
      )
    end
    let(:validator) { instance_double(ServiceBot::Validators::AiAgentDeployValidation, valid?: true) }

    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(ServiceBot::Validators::AiAgentDeployValidation).to receive(:new).and_return(validator)
      allow(ServiceBot::AiAgent::Deploy::SupportPortal).to receive(:new).and_return(service_double)
      allow(Rails.logger).to receive(:info)
    end

    it 'POST #save_draft returns ok on success' do
      post :save_draft, params: { channel: 'support_portal', instance_id: '29', agent_id: 'A-1' }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'POST #save_draft returns not_found when service raises RecordNotFound' do
      allow(service_double).to receive(:save_draft).and_raise(ActiveRecord::RecordNotFound)
      post :save_draft, params: { channel: 'support_portal', instance_id: '29', agent_id: 'A-1' }, format: :json
      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)['error']).to eq('AI Agent not found')
    end

    it 'POST #deploy returns ok on success' do
      post :deploy, params: { channel: 'support_portal', instance_id: '29', agent_id: 'A-1' }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'POST #deploy returns not_found when service raises RecordNotFound' do
      allow(service_double).to receive(:deploy).and_raise(ActiveRecord::RecordNotFound)
      post :deploy, params: { channel: 'support_portal', instance_id: '29', agent_id: 'A-1' }, format: :json
      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)['error']).to eq('AI Agent not found')
    end

    it 'POST #update_deploy returns ok on success' do
      post :update_deploy, params: { channel: 'support_portal', instance_id: '29', agent_id: 'A-1' }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'POST #update_deploy returns not_found when service raises RecordNotFound' do
      allow(service_double).to receive(:update_deploy).and_raise(ActiveRecord::RecordNotFound)
      post :update_deploy, params: { channel: 'support_portal', instance_id: '29', agent_id: 'A-1' }, format: :json
      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)['error']).to eq('Channel mapping not found')
    end

    it 'POST #undeploy returns ok on success' do
      post :undeploy, params: { channel: 'support_portal', instance_id: '29', agent_id: 'A-1' }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'POST #undeploy returns not_found when service raises RecordNotFound' do
      allow(service_double).to receive(:undeploy).and_raise(ActiveRecord::RecordNotFound)
      post :undeploy, params: { channel: 'support_portal', instance_id: '29', agent_id: 'A-1' }, format: :json
      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)['error']).to eq('Channel mapping not found')
    end
  end

  describe '#deploy_params helpers' do
    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    end

    it 'build_deploy_params_hash includes normalized captured channel' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(channel: 'slack', instance_id: 'W1'))
      controller.instance_variable_set(:@captured_channel, 'SLACK')
      result = controller.send(:build_deploy_params_hash)
      expect(result[:channel]).to eq('SLACK')
      expect(result[:channel_instance_id]).to eq('W1')
    end

    it 'validator memoizes the validation object' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(channel: 'support_portal', instance_id: '29'))
      validator = instance_double(ServiceBot::Validators::AiAgentDeployValidation)
      expect(ServiceBot::Validators::AiAgentDeployValidation).to receive(:new).once.and_return(validator)
      first = controller.send(:validator)
      second = controller.send(:validator)
      expect(first).to eq(second)
    end
  end

  describe '#update_mapping_launched_channels' do
    before do
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(
          agent_id: 'AG-1',
          instance_id: 'I-1',
          launched_channels: [{ id: 'C1' }]
        )
      )
    end

    it 'returns early when agent_id is blank' do
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(
          agent_id: '',
          instance_id: 'I-1',
          launched_channels: [{ id: 'C1' }]
        )
      )
      expect(controller).not_to receive(:find_mapping_for_launched_channels)
      controller.send(:update_mapping_launched_channels, 'MS_TEAMS')
    end

    it 'returns early when launched_channels is blank' do
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(
          agent_id: 'AG-1',
          instance_id: 'I-1',
          launched_channels: []
        )
      )
      expect(controller).not_to receive(:find_mapping_for_launched_channels)
      controller.send(:update_mapping_launched_channels, 'MS_TEAMS')
    end

    it 'returns early when mapping is not found' do
      allow(controller).to receive(:find_mapping_for_launched_channels).and_return(nil)
      controller.send(:update_mapping_launched_channels, 'MS_TEAMS')
    end

    it 'updates launched_channels and saves mapping when found' do
      mapping = instance_double(AiAgentChannelMapping)
      expect(controller).to receive(:find_mapping_for_launched_channels).with('MS_TEAMS').and_return(mapping)
      expect(mapping).to receive(:launched_channels=).with([{ 'id' => 'C1' }])
      expect(mapping).to receive(:save!)
      controller.send(:update_mapping_launched_channels, 'MS_TEAMS')
    end

    it 'logs and swallows errors from save!' do
      mapping = instance_double(AiAgentChannelMapping)
      allow(controller).to receive(:find_mapping_for_launched_channels).and_return(mapping)
      allow(mapping).to receive(:launched_channels=)
      allow(mapping).to receive(:save!).and_raise(StandardError, 'db boom')
      expect(Rails.logger).to receive(:error).with(/update_mapping_launched_channels failed:.*db boom/)
      expect { controller.send(:update_mapping_launched_channels, 'MS_TEAMS') }.not_to raise_error
    end
  end

  describe '#find_mapping_for_launched_channels' do
    let(:ai_agents_relation) { double('AiAgentsRelation') }
    let(:mappings_relation) { double('MappingsRelation') }
    let(:ai_agent_record) { double('AiAgent', id: 42) }
    let(:mapping_record) { double('AiAgentChannelMapping') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:ai_agents).and_return(ai_agents_relation)
      allow(account).to receive(:ai_agent_channel_mappings).and_return(mappings_relation)
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(agent_id: 'AG-1', instance_id: 'I-1')
      )
    end

    it 'normalizes slack to SLACK and finds mapping' do
      expect(ai_agents_relation).to receive(:find_by).with(agent_id: 'AG-1').and_return(ai_agent_record)
      expect(mappings_relation).to receive(:find_by).with(
        ai_agent_id: 42,
        channel: 'SLACK',
        channel_instance_id: 'I-1'
      ).and_return(mapping_record)
      expect(controller.send(:find_mapping_for_launched_channels, 'slack')).to eq(mapping_record)
    end

    it 'returns nil when ai_agent is missing' do
      expect(ai_agents_relation).to receive(:find_by).with(agent_id: 'AG-1').and_return(nil)
      expect(controller.send(:find_mapping_for_launched_channels, 'MS_TEAMS')).to be_nil
    end
  end

  describe 'skip_before_action' do
    it 'skips check_privilege' do
      filters = controller.class._process_action_callbacks.filter_map { |c| c.filter if c.kind == :before }
      expect(filters).not_to include(:check_privilege)
    end

    it 'skips ensure_proper_protocol' do
      filters = controller.class._process_action_callbacks.filter_map { |c| c.filter if c.kind == :before }
      expect(filters).not_to include(:ensure_proper_protocol)
    end

    it 'skips load_object' do
      filters = controller.class._process_action_callbacks.filter_map { |c| c.filter if c.kind == :before }
      expect(filters).not_to include(:load_object)
    end

    it 'skips build_object' do
      filters = controller.class._process_action_callbacks.filter_map { |c| c.filter if c.kind == :before }
      expect(filters).not_to include(:build_object)
    end
  end

  describe 'before_action' do
    it 'includes check_chat_ai_agent_feature' do
      filters = controller.class._process_action_callbacks.filter_map { |c| c.filter if c.kind == :before }
      expect(filters).to include(:check_chat_ai_agent_feature)
    end

    it 'includes validate_deploy_params' do
      filters = controller.class._process_action_callbacks.filter_map { |c| c.filter if c.kind == :before }
      expect(filters).to include(:validate_deploy_params)
    end
  end
end
