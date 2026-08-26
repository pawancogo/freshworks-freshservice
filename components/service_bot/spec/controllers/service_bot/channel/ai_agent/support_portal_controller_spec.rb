# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe ServiceBot::Channel::AiAgent::SupportPortalController, type: :controller do
  routes { ServiceBot::Engine.routes }

  let(:account) { Account.current }
  let(:ai_agent) { create_ai_agent }
  let(:portal) { account.main_portal_from_cache }
  let(:user) { create_dummy_customer }
  let(:testing_config_service) { instance_double(ServiceBot::AiAgent::Services::TestingConfigService) }
  let(:chatbot_setting) { instance_double(ChatbotSetting, rts_account_id: 'test-rts-account') }

  before do
    account.make_current
    User.current = user
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    allow(account).to receive(:chatbot_setting).and_return(chatbot_setting)
    allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:set_activation_reminder)
    allow(testing_config_service).to receive(:cancel_activation_reminder)
    allow(testing_config_service).to receive(:clear_cache)
    allow(testing_config_service).to receive(:disable_testing_mode)
    allow(account).to receive(:clear_ai_agent_testing_cache)
    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe 'PUT #save_draft' do
    let(:params) do
      {
        agent_id: ai_agent.agent_id,
        instance_id: portal.id.to_s,
        testing_mode: true,
        testing_group: { users: [user.id] }
      }
    end

    it 'returns ok status' do
      put :save_draft, params: params, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'creates ai_agent_channel_mapping' do
      expect do
        put :save_draft, params: params, format: :json
      end.to change(AiAgentChannelMapping, :count).by(1)
    end

    it 'returns channel_mapping in response' do
      put :save_draft, params: params, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response['channel_mapping']).to be_present
      expect(json_response['channel_mapping']['channel']).to eq('support_portal')
    end

    context 'with validation errors' do
      let(:params) do
        {
          agent_id: ai_agent.agent_id,
          instance_id: portal.id.to_s,
          testing_mode: true,
          testing_group: { users: [] }
        }
      end

      it 'returns bad_request status' do
        put :save_draft, params: params, format: :json
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'when ai_agent not found' do
      let(:params) do
        {
          agent_id: 'invalid-agent-id',
          instance_id: portal.id.to_s
        }
      end

      it 'returns not_found status' do
        put :save_draft, params: params, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'POST #deploy' do
    let(:params) do
      {
        agent_id: ai_agent.agent_id,
        instance_id: portal.id.to_s,
        testing_mode: true,
        testing_group: { users: [user.id] }
      }
    end

    it 'returns ok status' do
      post :deploy, params: params, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'creates mapping with active status' do
      post :deploy, params: params, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response['channel_mapping']['agent_status']).to eq('active')
    end

    it 'sets deployed_at timestamp' do
      post :deploy, params: params, format: :json
      mapping = AiAgentChannelMapping.last
      expect(mapping.deployed_at).to be_present
    end

    context 'when ai_agent not found' do
      let(:params) do
        {
          agent_id: 'nonexistent-agent-id',
          instance_id: portal.id.to_s,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      it 'returns not_found status' do
        post :deploy, params: params, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'with testing_mode false' do
      let(:params) do
        {
          agent_id: ai_agent.agent_id,
          instance_id: portal.id.to_s,
          testing_mode: false
        }
      end

      it 'returns deployed status in deployment' do
        post :deploy, params: params, format: :json
        json_response = JSON.parse(response.body)
        expect(json_response['channel_mapping']['deployment']['status']).to eq('deployed')
      end
    end
  end

  describe 'PUT #update_deploy' do
    let!(:existing_mapping) do
      create_ai_agent_channel_mapping(
        ai_agent_id: ai_agent.id,
        channel: :support_portal,
        channel_instance_id: portal.id.to_s,
        status: :active
      )
    end

    let(:params) do
      {
        agent_id: ai_agent.agent_id,
        instance_id: portal.id.to_s,
        testing_mode: false
      }
    end

    it 'returns ok status' do
      put :update_deploy, params: params, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'updates testing_mode' do
      put :update_deploy, params: params, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response['channel_mapping']['testing_mode']).to be false
    end

    context 'when mapping does not exist' do
      before do
        existing_mapping.destroy
      end

      it 'returns not_found status' do
        put :update_deploy, params: params, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'PUT #undeploy' do
    let!(:existing_mapping) do
      create_ai_agent_channel_mapping(
        ai_agent_id: ai_agent.id,
        channel: :support_portal,
        channel_instance_id: portal.id.to_s,
        status: :active
      )
    end

    let(:params) do
      {
        agent_id: ai_agent.agent_id,
        instance_id: portal.id.to_s
      }
    end

    it 'returns ok status' do
      put :undeploy, params: params, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'changes status to draft' do
      put :undeploy, params: params, format: :json
      json_response = JSON.parse(response.body)
      expect(json_response['channel_mapping']['agent_status']).to eq('draft')
    end

    context 'when mapping does not exist' do
      before do
        existing_mapping.destroy
      end

      it 'returns not_found status' do
        put :undeploy, params: params, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'POST #deploy with unknown channel' do
    it 'returns bad_request when deploy_service_class cannot resolve channel' do
      allow(controller).to receive(:deploy_service_class)
        .and_raise(ActionController::BadRequest, 'Unknown channel: "unknown_channel"')
      allow(controller).to receive(:validate_deploy_params).and_return(true)

      post :deploy, params: { agent_id: ai_agent.agent_id, instance_id: portal.id.to_s }, format: :json
      expect(response).to have_http_status(:bad_request)
    end
  end

  describe 'response structure' do
    let(:params) do
      {
        agent_id: ai_agent.agent_id,
        instance_id: portal.id.to_s,
        testing_mode: true,
        testing_group: { users: [user.id] }
      }
    end

    it 'includes all required fields' do
      post :deploy, params: params, format: :json
      json_response = JSON.parse(response.body)
      mapping = json_response['channel_mapping']

      expect(mapping['id']).to be_present
      expect(mapping['ai_agent_id']).to eq(ai_agent.agent_id)
      expect(mapping['channel']).to eq('support_portal')
      expect(mapping['name']).to eq("#{portal.full_url.to_s.chomp('/')}/support/home")
      expect(mapping['channel_instance_id']).to eq(portal.id.to_s)
      expect(mapping['agent_status']).to eq('active')
      expect(mapping['testing_mode']).to be true
      expect(mapping['deployment']['status']).to eq('deployed_with_testing')
      expect(mapping['deployment']['agent']['id']).to eq(ai_agent.agent_id.to_s)
      expect(mapping['deployment']['agent']['name']).to eq(ai_agent.name)
      testing_users = mapping.dig('deployment', 'testing_group', 'users')
      expect(testing_users.map { |testing_user| testing_user['id'] }).to eq([user.id])
    end
  end
end
