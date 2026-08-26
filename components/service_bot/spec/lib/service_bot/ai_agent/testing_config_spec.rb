# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../helpers/ai_agent_factory'

RSpec.describe ServiceBot::AiAgent::TestingConfig, type: :unit do
  include AiAgentFactory
  let(:account) { Account.current }
  let(:ai_agent) { create_ai_agent }
  let(:mapping) do
    build_ai_agent_channel_mapping(
      ai_agent_id: ai_agent.id,
      channel: :support_portal,
      channel_instance_id: '29'
    )
  end
  let(:params) { { testing_mode: true, testing_group: { users: [1, 2] } } }
  let(:testing_config_service) { instance_double(ServiceBot::AiAgent::Services::TestingConfigService) }

  before do
    account.make_current
    allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:clear_cache)
    allow(testing_config_service).to receive(:disable_testing_mode)
    allow(testing_config_service).to receive(:set_activation_reminder)
    allow(SidekiqWorker).to receive(:enqueue)
  end

  let(:testing_config) do
    described_class.new(mapping: mapping, ai_agent: ai_agent, params: params)
  end

  describe '#initialize' do
    it 'sets mapping' do
      expect(testing_config.instance_variable_get(:@mapping)).to eq(mapping)
    end

    it 'sets ai_agent' do
      expect(testing_config.instance_variable_get(:@ai_agent)).to eq(ai_agent)
    end

    it 'sets params' do
      expect(testing_config.instance_variable_get(:@params)).to eq(params)
    end

    it 'initializes config_handler based on channel' do
      expect(testing_config.config_handler).to be_a(ServiceBot::AiAgent::TestingConfiguration::SupportPortal)
    end
  end

  describe 'PLATFORM_HANDLERS' do
    it 'maps support_portal to SupportPortal handler' do
      expect(described_class::PLATFORM_HANDLERS['support_portal']).to eq(ServiceBot::AiAgent::TestingConfiguration::SupportPortal)
    end
  end

  describe '#call' do
    it 'delegates to config_handler.call' do
      expect(testing_config.config_handler).to receive(:call)
      testing_config.call
    end
  end

  describe 'handler selection' do
    context 'for support_portal channel' do
      it 'uses SupportPortal handler' do
        expect(testing_config.config_handler).to be_a(ServiceBot::AiAgent::TestingConfiguration::SupportPortal)
      end
    end

    context 'for unknown channel' do
      let(:mapping) do
        m = build_ai_agent_channel_mapping(
          ai_agent_id: ai_agent.id,
          channel: :support_portal,
          channel_instance_id: '29'
        )
        allow(m).to receive(:channel).and_return('unknown')
        m
      end

      it 'falls back to BaseTestingConfiguration handler' do
        expect(testing_config.config_handler).to be_a(ServiceBot::AiAgent::TestingConfiguration::BaseTestingConfiguration)
      end
    end
  end
end
