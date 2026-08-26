# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe ServiceBot::AiAgent::Deploy::SupportPortal, type: :unit do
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
    allow(account).to receive(:chatbot_setting).and_return(chatbot_setting)
    allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:clear_cache)
    allow(testing_config_service).to receive(:disable_testing_mode)
    allow(testing_config_service).to receive(:set_activation_reminder)
    allow(testing_config_service).to receive(:cancel_activation_reminder)
    allow(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache)
    allow(SidekiqWorker).to receive(:enqueue)
  end

  let(:deploy_service) do
    described_class.new(
      ai_agent_id: ai_agent.agent_id,
      instance_id: portal.id.to_s,
      params: params
    )
  end

  describe '#channel_type' do
    let(:params) { {} }

    it 'returns support_portal' do
      expect(deploy_service.send(:channel_type)).to eq('support_portal')
    end
  end

  describe '#instance_name' do
    let(:params) { {} }

    it 'returns portal full_url' do
      expect(deploy_service.send(:instance_name)).to eq("#{portal.full_url.to_s.chomp('/')}/support/home")
    end

    context 'when portal is not found' do
      let(:deploy_service) do
        described_class.new(
          ai_agent_id: ai_agent.agent_id,
          instance_id: '99999',
          params: {}
        )
      end

      it 'returns instance_id as fallback' do
        expect(deploy_service.send(:instance_name)).to eq('99999')
      end
    end
  end

  describe '#portal' do
    let(:params) { {} }

    it 'finds portal by instance_id' do
      expect(deploy_service.send(:portal)).to eq(portal)
    end

    it 'caches the portal' do
      allow(account.portals).to receive(:find_by).and_return(portal)
      deploy_service.send(:portal)
      deploy_service.send(:portal)
      expect(account.portals).to have_received(:find_by).once
    end
  end

  describe 'full deployment flow' do
    context 'save_draft -> deploy -> undeploy' do
      let(:params) do
        {
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      it 'transitions through all states correctly' do
        draft_result = deploy_service.save_draft
        expect(draft_result[:channel_mapping][:agent_status]).to eq('draft')
        expect(draft_result[:channel_mapping][:deployment][:status]).to eq('undeployed_with_testing')

        deploy_result = deploy_service.deploy
        expect(deploy_result[:channel_mapping][:agent_status]).to eq('active')
        expect(deploy_result[:channel_mapping][:deployment][:status]).to eq('deployed_with_testing')

        undeploy_result = deploy_service.undeploy
        expect(undeploy_result[:channel_mapping][:agent_status]).to eq('draft')
      end
    end

    context 'deploy with testing -> launch to everyone' do
      it 'transitions from deployed_with_testing to deployed' do
        params = { testing_mode: true, testing_group: { users: [user.id] } }
        service = described_class.new(ai_agent_id: ai_agent.agent_id, instance_id: portal.id.to_s, params: params)
        deploy_result = service.deploy
        expect(deploy_result[:channel_mapping][:deployment][:status]).to eq('deployed_with_testing')

        params = { testing_mode: false }
        service = described_class.new(ai_agent_id: ai_agent.agent_id, instance_id: portal.id.to_s, params: params)
        update_result = service.update_deploy
        expect(update_result[:channel_mapping][:deployment][:status]).to eq('deployed')
        expect(update_result[:channel_mapping][:testing_mode]).to be false
      end
    end
  end
end
