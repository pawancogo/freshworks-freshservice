# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../helpers/ai_agent_factory'

RSpec.describe ServiceBot::AiAgent::TestingConfiguration::SupportPortal, type: :unit do
  include AiAgentFactory
  let(:account) { Account.current }
  let(:ai_agent) { create_ai_agent }
  let(:user) { create_dummy_customer }
  let(:testing_config_service) { instance_double(ServiceBot::AiAgent::Services::TestingConfigService) }

  let(:mapping) do
    build_ai_agent_channel_mapping(
      ai_agent_id: ai_agent.id,
      channel: :support_portal,
      channel_instance_id: '29'
    )
  end

  let(:params) { { testing_mode: true, testing_group: { users: [user.id] } } }

  let(:config) do
    described_class.new(mapping: mapping, ai_agent: ai_agent, params: params)
  end

  before do
    account.make_current
    User.current = user
    allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:clear_cache)
    allow(testing_config_service).to receive(:disable_testing_mode)
    allow(testing_config_service).to receive(:set_activation_reminder)
    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe '#channel_type' do
    it 'returns support_portal' do
      expect(config.send(:channel_type)).to eq('support_portal')
    end
  end

  describe 'inheritance' do
    it 'inherits from Base' do
      expect(described_class.superclass).to eq(ServiceBot::AiAgent::TestingConfiguration::BaseTestingConfiguration)
    end
  end

  describe '#call' do
    context 'when activating testing mode' do
      let(:params) { { testing_mode: true, testing_group: { users: [user.id] } } }

      before do
        mapping.testing_mode = false
      end

      it 'updates testing_mode' do
        config.call
        expect(mapping.testing_mode).to be true
      end

      it 'clears testing config cache after updating users' do
        expect(testing_config_service).to receive(:clear_cache)
        config.call
      end

      it 'schedules activation reminder' do
        expect(testing_config_service).to receive(:set_activation_reminder)
        config.call
      end

      it 'sends notifications' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          hash_including(platform: 'support_portal')
        )
        config.call
      end
    end

    context 'when disabling testing mode' do
      let(:params) { { testing_mode: false } }

      before do
        mapping.testing_mode = true
        mapping.testing_group = { users: [user.id] }
      end

      it 'does not call TestingConfigService#disable_testing_mode from this layer' do
        expect(testing_config_service).not_to receive(:disable_testing_mode)
        config.call
      end

      it 'sets testing_mode to false' do
        config.call
        expect(mapping.testing_mode).to be false
      end
    end
  end
end
