# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe ServiceBot::AiAgent::Deploy::Slack, type: :unit do
  let(:account) { Account.current }
  let(:ai_agent) { create_ai_agent }
  let(:user) { create_dummy_customer }
  let(:workspace_id) { 'W0123456789' }
  let(:testing_config_service) { instance_double(ServiceBot::AiAgent::Services::TestingConfigService) }
  let(:workspace) { double('CurrentWorkspace', inputs_config: { workspace_name: 'ACME Slack' }) }

  let(:whitelist_cleanup_service) { instance_double(ServiceBot::AiAgent::Services::WhitelistCleanupService, call: nil) }
  let(:whitelist_ensure_service) { instance_double(ServiceBot::AiAgent::Services::WhitelistEnsureService, call: nil) }

  before do
    account.make_current
    User.current = user
    allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:clear_cache)
    allow(testing_config_service).to receive(:disable_testing_mode)
    allow(testing_config_service).to receive(:set_activation_reminder)
    allow(testing_config_service).to receive(:cancel_activation_reminder)
    allow(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache)
    allow(SidekiqWorker).to receive(:enqueue)
    allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).and_return(workspace)
    allow(ServiceBot::AiAgent::Services::WhitelistCleanupService).to receive(:new).and_return(whitelist_cleanup_service)
    allow(ServiceBot::AiAgent::Services::WhitelistEnsureService).to receive(:new).and_return(whitelist_ensure_service)
  end

  let(:deploy_service) do
    described_class.new(
      ai_agent_id: ai_agent.agent_id,
      instance_id: workspace_id,
      params: params
    )
  end

  describe '#channel_type' do
    let(:params) { {} }

    it 'returns SLACK' do
      expect(deploy_service.send(:channel_type)).to eq('SLACK')
    end
  end

  describe '#instance_name' do
    let(:params) { {} }

    it 'returns workspace name from CurrentWorkspace' do
      expect(deploy_service.send(:instance_name)).to eq('ACME Slack')
    end

    context 'when workspace name is blank' do
      let(:workspace) { double('CurrentWorkspace', inputs_config: { workspace_name: '' }) }

      it 'returns instance_id as fallback' do
        expect(deploy_service.send(:instance_name)).to eq(workspace_id)
      end
    end

    context 'when CurrentWorkspace raises error' do
      before do
        allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).and_raise(StandardError)
      end

      it 'returns instance_id as fallback' do
        expect(deploy_service.send(:instance_name)).to eq(workspace_id)
      end
    end
  end

  describe '#deploy with launched_channels' do
    let(:launched_channels) do
      [{ id: 'C123', channel_name: 'general' }]
    end
    let(:params) do
      {
        testing_mode: false,
        launched_channels: launched_channels
      }
    end

    it 'persists launched_channels on the mapping' do
      deploy_service.deploy
      mapping = AiAgentChannelMapping.last
      expect(mapping.launched_channels).to be_present
    end

    it 'includes launched_channels in response when not in testing mode' do
      result = deploy_service.deploy
      expect(result[:channel_mapping][:launched_channels]).to be_present
    end

    it 're-publishes whitelisting to freshconnect after the mapping is saved' do
      expect(ServiceBot::AiAgent::Services::WhitelistEnsureService).to receive(:new) do |mapping:|
        expect(mapping.channel).to eq('SLACK')
        expect(mapping.channel_instance_id).to eq(workspace_id)
        expect(mapping.status).to eq('active')
        whitelist_ensure_service
      end
      expect(whitelist_ensure_service).to receive(:call)
      deploy_service.deploy
    end
  end

  describe '#update_deploy' do
    let!(:existing_mapping) do
      create_ai_agent_channel_mapping(
        ai_agent_id: ai_agent.id,
        channel: :SLACK,
        channel_instance_id: workspace_id,
        status: :active
      )
    end
    let(:params) do
      {
        testing_mode: false,
        launched_channels: [{ id: 'C123', channel_name: 'general' }]
      }
    end

    it 're-publishes whitelisting to freshconnect after the mapping is saved' do
      expect(ServiceBot::AiAgent::Services::WhitelistEnsureService).to receive(:new).with(
        mapping: an_instance_of(AiAgentChannelMapping)
      ).and_return(whitelist_ensure_service)
      expect(whitelist_ensure_service).to receive(:call)
      deploy_service.update_deploy
    end
  end

  describe '#deploy with testing_mode' do
    let(:params) do
      {
        testing_mode: true,
        testing_group: { users: [user.id] }
      }
    end

    it 'creates mapping with active status' do
      result = deploy_service.deploy
      expect(result[:channel_mapping][:agent_status]).to eq('active')
      expect(result[:channel_mapping][:channel]).to eq('SLACK')
    end

    it 'invalidates cache after transaction' do
      expect(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache).with(account.id, 'SLACK', workspace_id)
      deploy_service.deploy
    end
  end

  describe '#save_draft' do
    let(:params) do
      {
        testing_mode: true,
        testing_group: {
          users: [user.id],
          channels: [{ id: 'C123', channel_name: 'test-channel' }]
        }
      }
    end

    it 'persists channels in testing_group' do
      deploy_service.save_draft
      mapping = AiAgentChannelMapping.last
      channels = mapping.testing_group['channels'] || mapping.testing_group[:channels]
      expect(channels).to be_present
    end
  end

  describe '#undeploy' do
    let!(:existing_mapping) do
      create_ai_agent_channel_mapping(
        ai_agent_id: ai_agent.id,
        channel: :SLACK,
        channel_instance_id: workspace_id,
        status: :active
      )
    end
    let(:params) { {} }

    it 'changes status to draft' do
      result = deploy_service.undeploy
      expect(result[:channel_mapping][:agent_status]).to eq('draft')
    end

    it 'cancels activation reminder when testing_mode is off' do
      expect(testing_config_service).to receive(:cancel_activation_reminder)
      deploy_service.undeploy
    end

    it 'clears freshconnect whitelisting for the workspace' do
      expect(ServiceBot::AiAgent::Services::WhitelistCleanupService).to receive(:new).with(
        channel_type: 'SLACK', channel_instance_id: workspace_id
      ).and_return(whitelist_cleanup_service)
      expect(whitelist_cleanup_service).to receive(:call)
      deploy_service.undeploy
    end

    it 'invokes cleanup after the mapping has been flipped to :draft' do
      expect(whitelist_cleanup_service).to receive(:call) do
        expect(existing_mapping.reload.status).to eq('draft')
      end
      deploy_service.undeploy
    end
  end
end
