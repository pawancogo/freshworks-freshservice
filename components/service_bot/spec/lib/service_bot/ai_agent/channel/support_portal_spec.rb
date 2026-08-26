# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../helpers/ai_agent_factory'

RSpec.describe ServiceBot::AiAgent::Channel::SupportPortal, type: :unit do
  include AiAgentFactory
  let(:account) { Account.current }
  let(:channel_mappings_cache) { {} }
  let(:ai_agents_cache) { {} }
  let(:portal) { account.main_portal_from_cache }

  let(:channel_handler) do
    described_class.new(account, channel_mappings_cache, ai_agents_cache)
  end

  before do
    account.make_current
  end

  describe '#channel_type' do
    it 'returns support_portal' do
      expect(channel_handler.send(:channel_type)).to eq('support_portal')
    end
  end

  describe '#installed?' do
    it 'always returns true' do
      expect(channel_handler.send(:installed?)).to be true
    end
  end

  describe '#multi_instance?' do
    it 'returns false' do
      expect(channel_handler.send(:multi_instance?)).to be false
    end
  end

  describe '#instances' do
    it 'returns account portals' do
      expect(channel_handler.send(:instances)).to eq(account.portals.to_a)
    end

    it 'caches the result' do
      allow(account).to receive(:portals).and_return(double(to_a: [portal]))
      channel_handler.send(:instances)
      channel_handler.send(:instances)
      expect(account).to have_received(:portals).once
    end
  end

  describe '#instance_id' do
    it 'returns portal id as string' do
      expect(channel_handler.send(:instance_id, portal)).to eq(portal.id.to_s)
    end
  end

  describe '#instance_name' do
    it 'returns portal full_url with support home path' do
      expect(channel_handler.send(:instance_name, portal)).to eq("#{portal.full_url.to_s.chomp('/')}/support/home")
    end
  end

  describe '#instance_display_name' do
    it 'returns portal name' do
      expect(channel_handler.send(:instance_display_name, portal)).to eq(portal.name)
    end
  end

  describe '#build_channel' do
    before do
      allow(account).to receive(:virtual_agent_portal_enabled?).and_return(true)
    end

    it 'returns correct structure' do
      result = channel_handler.build_channel

      expect(result[:type]).to eq('support_portal')
      expect(result[:multi_instance]).to be false
      expect(result[:installed]).to be true
      expect(result[:va_enabled]).to be true
      expect(result[:instances]).to be_an(Array)
    end

    it 'returns va_enabled from portal virtual agent config' do
      allow(account).to receive(:virtual_agent_portal_enabled?).and_return(false)

      result = channel_handler.build_channel

      expect(result[:va_enabled]).to be false
    end

    it 'includes portal instances' do
      result = channel_handler.build_channel

      expect(result[:instances].size).to eq(account.portals.count)
    end
  end

  describe '#build_instances_detail' do
    context 'with deployed agent' do
      let(:ai_agent) { create_ai_agent }
      let(:mapping) do
        create_ai_agent_channel_mapping(
          ai_agent_id: ai_agent.id,
          channel: :support_portal,
          channel_instance_id: portal.id.to_s,
          status: :active
        )
      end
      let(:channel_mappings_cache) { { ['support_portal', portal.id.to_s] => [mapping] } }
      let(:ai_agents_cache) { { ai_agent.id => ai_agent } }

      it 'includes deployment info with agent' do
        result = channel_handler.build_instances_detail

        instance = result.find { |i| i[:id] == portal.id.to_s }
        expect(instance[:name]).to eq("#{portal.full_url.to_s.chomp('/')}/support/home")
        expect(instance[:display_name]).to eq(portal.name)
        expect(instance[:deployments].first[:status]).to eq('deployed')
        expect(instance[:deployments].first[:agent][:name]).to eq(ai_agent.name)
      end
    end

    context 'without deployed agent' do
      it 'returns not_configured status' do
        result = channel_handler.build_instances_detail

        instance = result.find { |i| i[:id] == portal.id.to_s }
        expect(instance[:name]).to eq("#{portal.full_url.to_s.chomp('/')}/support/home")
        expect(instance[:display_name]).to eq(portal.name)
        expect(instance[:deployments].first[:status]).to eq('not_configured')
      end
    end
  end
end
