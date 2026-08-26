# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../helpers/ai_agent_factory'

RSpec.describe ServiceBot::AiAgent::Deploy::BaseDeploy, type: :unit do
  let(:account) { Account.current }
  let(:ai_agent) { create_ai_agent }
  let(:portal) { account.main_portal_from_cache }
  let(:user) { create_dummy_customer }
  let(:testing_config_service) { instance_double(ServiceBot::AiAgent::Services::TestingConfigService) }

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
    stub_rts_registration
  end

  def stub_rts_registration
    stub_request(:post, %r{rts.*account/register})
      .to_return(status: 200, body: { id: 'rts-account-123', key: 'rts-key-456' }.to_json, headers: { 'Content-Type' => 'application/json' })
  end

  let(:deploy_service) do
    ServiceBot::AiAgent::Deploy::SupportPortal.new(
      ai_agent_id: ai_agent.agent_id,
      instance_id: portal.id.to_s,
      params: params
    )
  end

  describe 'LOG_TAG constant' do
    it 'has correct value' do
      expect(described_class::LOG_TAG).to eq('[AiAgentDeploy]')
    end
  end

  describe '#initialize' do
    let(:params) { {} }

    it 'sets account from Account.current' do
      expect(deploy_service.instance_variable_get(:@account)).to eq(account)
    end

    it 'finds ai_agent by agent_id' do
      expect(deploy_service.instance_variable_get(:@ai_agent)).to eq(ai_agent)
    end

    it 'sets instance_id' do
      expect(deploy_service.instance_variable_get(:@instance_id)).to eq(portal.id.to_s)
    end

    context 'with nil params' do
      let(:deploy_service) do
        ServiceBot::AiAgent::Deploy::SupportPortal.new(
          ai_agent_id: ai_agent.agent_id,
          instance_id: portal.id.to_s,
          params: nil
        )
      end

      it 'handles nil params gracefully' do
        expect(deploy_service.instance_variable_get(:@params)).to eq({}.with_indifferent_access)
      end
    end

    context 'when ai_agent not found' do
      it 'raises RecordNotFound' do
        expect do
          ServiceBot::AiAgent::Deploy::SupportPortal.new(
            ai_agent_id: 'invalid-agent-id',
            instance_id: portal.id.to_s,
            params: {}
          )
        end.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  describe '#save_draft' do
    let(:params) do
      {
        testing_mode: true,
        testing_group: { users: [user.id] }
      }
    end

    it 'creates new mapping with draft status' do
      result = deploy_service.save_draft

      expect(result[:channel_mapping][:agent_status]).to eq('draft')
    end

    it 'sets testing_mode from params' do
      result = deploy_service.save_draft

      expect(result[:channel_mapping][:testing_mode]).to be true
    end

    it 'persists the mapping' do
      expect { deploy_service.save_draft }.to change(AiAgentChannelMapping, :count).by(1)
    end

    it 'returns correct response structure' do
      result = deploy_service.save_draft

      expect(result).to have_key(:channel_mapping)
      expect(result[:channel_mapping]).to have_key(:id)
      expect(result[:channel_mapping]).to have_key(:ai_agent_id)
      expect(result[:channel_mapping]).to have_key(:channel)
      expect(result[:channel_mapping]).to have_key(:deployment)
    end

    context 'when mapping already exists' do
      before do
        create_ai_agent_channel_mapping(
          ai_agent_id: ai_agent.id,
          channel: :support_portal,
          channel_instance_id: portal.id.to_s,
          status: :active
        )
      end

      it 'updates existing mapping' do
        expect { deploy_service.save_draft }.not_to change(AiAgentChannelMapping, :count)
      end

      it 'changes status to draft' do
        result = deploy_service.save_draft
        expect(result[:channel_mapping][:agent_status]).to eq('draft')
      end
    end
  end

  describe '#deploy' do
    let(:params) do
      {
        testing_mode: true,
        testing_group: { users: [user.id] }
      }
    end

    it 'creates mapping with active status' do
      result = deploy_service.deploy

      expect(result[:channel_mapping][:agent_status]).to eq('active')
    end

    it 'sets deployed_at timestamp' do
      deploy_service.deploy

      mapping = AiAgentChannelMapping.last
      expect(mapping.deployed_at).to be_present
    end

    it 'sets deployed_by to current user' do
      deploy_service.deploy

      mapping = AiAgentChannelMapping.last
      expect(mapping.deployed_by).to eq(user.id)
    end

    it 'returns deployment status deployed_with_testing' do
      result = deploy_service.deploy

      expect(result[:channel_mapping][:deployment][:status]).to eq('deployed_with_testing')
    end

    context 'with testing_mode false' do
      let(:params) { { testing_mode: false } }

      it 'returns deployment status deployed' do
        result = deploy_service.deploy

        expect(result[:channel_mapping][:deployment][:status]).to eq('deployed')
      end
    end

    context 'when User.current is nil' do
      let(:params) { { testing_mode: false } }

      before { User.current = nil }

      it 'still executes deploy and leaves deployed_by nil' do
        result = deploy_service.deploy
        mapping = AiAgentChannelMapping.find(result[:channel_mapping][:id])
        expect(mapping.deployed_by).to be_nil
      end
    end
  end

  describe '#update_deploy' do
    let(:existing_mapping) do
      create_ai_agent_channel_mapping(
        ai_agent_id: ai_agent.id,
        channel: :support_portal,
        channel_instance_id: portal.id.to_s,
        status: :active
      )
    end

    before do
      existing_mapping
    end

    context 'transitioning to full deploy' do
      let(:params) { { testing_mode: false } }

      it 'updates testing_mode to false' do
        result = deploy_service.update_deploy

        expect(result[:channel_mapping][:testing_mode]).to be false
      end

      it 'returns deployed status' do
        result = deploy_service.update_deploy

        expect(result[:channel_mapping][:deployment][:status]).to eq('deployed')
      end
    end

    context 'updating testing group' do
      let(:new_user) { create_dummy_customer }
      let(:params) do
        {
          testing_mode: true,
          testing_group: { users: [user.id, new_user.id] }
        }
      end

      it 'updates testing group users' do
        result = deploy_service.update_deploy

        user_ids = result[:channel_mapping][:deployment][:testing_group][:users].map { |u| u[:id] }
        expect(user_ids).to include(user.id, new_user.id)
      end
    end

    context 'when mapping does not exist' do
      let(:params) { { testing_mode: false } }

      before do
        existing_mapping.destroy
      end

      it 'raises RecordNotFound' do
        expect { deploy_service.update_deploy }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    context 'when User.current is nil and deployed_by is blank' do
      let(:params) { { testing_mode: false } }

      before do
        User.current = nil
      end

      it 'keeps deployed_by nil through ||= assignment path' do
        result = deploy_service.update_deploy
        mapping = AiAgentChannelMapping.find(result[:channel_mapping][:id])
        expect(mapping.deployed_by).to be_nil
      end
    end
  end

  describe '#undeploy' do
    let(:existing_mapping) do
      create_ai_agent_channel_mapping(
        ai_agent_id: ai_agent.id,
        channel: :support_portal,
        channel_instance_id: portal.id.to_s,
        status: :active
      )
    end
    let(:params) { {} }

    before do
      existing_mapping
    end

    it 'changes status to draft' do
      result = deploy_service.undeploy

      expect(result[:channel_mapping][:agent_status]).to eq('draft')
    end

    it 'returns undeployed status' do
      result = deploy_service.undeploy

      expect(result[:channel_mapping][:deployment][:status]).to eq('undeployed')
    end

    context 'when mapping does not exist' do
      before do
        existing_mapping.destroy
      end

      it 'raises RecordNotFound' do
        expect { deploy_service.undeploy }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  describe '#invalidate_testing_cache' do
    let(:params) do
      {
        testing_mode: true,
        testing_group: { users: [user.id] }
      }
    end

    it 'clears the model-level cache after deploy' do
      expect(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache)
        .with(account.id, 'support_portal', portal.id.to_s)
      deploy_service.deploy
    end

    it 'cancels activation reminder when testing_mode is off' do
      params_no_testing = { testing_mode: false }
      service = ServiceBot::AiAgent::Deploy::SupportPortal.new(
        ai_agent_id: ai_agent.agent_id,
        instance_id: portal.id.to_s,
        params: params_no_testing
      )
      expect(testing_config_service).to receive(:cancel_activation_reminder)
      service.deploy
    end

    it 'creates TestingConfigService with correct ai_agent_id' do
      params_no_testing = { testing_mode: false }
      service = ServiceBot::AiAgent::Deploy::SupportPortal.new(
        ai_agent_id: ai_agent.agent_id,
        instance_id: portal.id.to_s,
        params: params_no_testing
      )
      expect(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).with(
        channel_type: 'support_portal',
        channel_instance_id: portal.id.to_s,
        ai_agent_id: ai_agent.id
      ).and_return(testing_config_service)
      service.deploy
    end
  end

  describe '#testing_config_service' do
    let(:params) { { testing_mode: false } }

    it 'builds TestingConfigService with ai_agent.id' do
      expect(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).with(
        channel_type: 'support_portal',
        channel_instance_id: portal.id.to_s,
        ai_agent_id: ai_agent.id
      ).and_return(testing_config_service)

      expect(deploy_service.send(:testing_config_service)).to eq(testing_config_service)
    end

    it 'passes nil ai_agent_id when ai_agent is unavailable' do
      deploy_service.instance_variable_set(:@ai_agent, nil)
      deploy_service.instance_variable_set(:@testing_config_service, nil)

      expect(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).with(
        channel_type: 'support_portal',
        channel_instance_id: portal.id.to_s,
        ai_agent_id: nil
      ).and_return(testing_config_service)

      deploy_service.send(:testing_config_service)
    end
  end

  describe 'abstract protected methods' do
    let(:params) { {} }
    let(:base_service) do
      described_class.new(
        ai_agent_id: ai_agent.agent_id,
        instance_id: portal.id.to_s,
        params: params
      )
    end

    it '#channel_type raises NotImplementedError' do
      expect { base_service.send(:channel_type) }.to raise_error(NotImplementedError)
    end

    it '#instance_name raises NotImplementedError' do
      expect { base_service.send(:instance_name) }.to raise_error(NotImplementedError)
    end
  end

  describe 'build_testing_group with empty users' do
    let(:existing_mapping) do
      m = create_ai_agent_channel_mapping(
        ai_agent_id: ai_agent.id,
        channel: :support_portal,
        channel_instance_id: portal.id.to_s,
        status: :active
      )
      m.testing_mode = true
      m.testing_group = { channels: [{ id: 'C1', channel_name: 'general' }] }
      m.save(validate: false)
      m
    end

    let(:params) do
      { testing_mode: true, testing_group: {} }
    end

    before { existing_mapping }

    it 'returns empty users array when testing_group has no users' do
      result = deploy_service.update_deploy
      tg = result[:channel_mapping][:deployment][:testing_group]
      expect(tg[:users]).to eq([])
    end
  end

  describe 'response structure' do
    let(:params) { { testing_mode: false } }

    it 'includes all required fields' do
      result = deploy_service.deploy

      mapping = result[:channel_mapping]
      expect(mapping[:id]).to be_present
      expect(mapping[:ai_agent_id]).to eq(ai_agent.agent_id)
      expect(mapping[:channel]).to eq('support_portal')
      expect(mapping[:name]).to eq("#{portal.full_url.to_s.chomp('/')}/support/home")
      expect(mapping[:channel_instance_id]).to eq(portal.id.to_s)
      expect(mapping[:agent_status]).to eq('active')
      expect(mapping[:testing_mode]).to be false
      expect(mapping[:deployment][:status]).to eq('deployed')
      expect(mapping[:deployment][:agent][:id]).to eq(ai_agent.agent_id.to_s)
      expect(mapping[:deployment][:agent][:name]).to eq(ai_agent.name)
    end

    context 'with testing_mode enabled' do
      let(:params) do
        {
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      it 'includes testing_group in deployment' do
        result = deploy_service.deploy

        expect(result[:channel_mapping][:deployment][:testing_group]).to be_present
        user_ids = result[:channel_mapping][:deployment][:testing_group][:users].map { |u| u[:id] }
        expect(user_ids).to eq([user.id])
      end
    end
  end

  describe '#build_profile_url' do
    let(:params) { {} }

    it 'returns nil when avatar lookup raises' do
      fake_user = double('User')
      allow(fake_user).to receive(:avatar_url_with_expiry).with(:thumb).and_raise(StandardError, 'avatar boom')

      expect(deploy_service.send(:build_profile_url, fake_user)).to be_nil
    end
  end
end
