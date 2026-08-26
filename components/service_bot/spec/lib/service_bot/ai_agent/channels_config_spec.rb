# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::ChannelsConfig, type: :unit do
  let(:account) { Account.current }
  let(:service) { described_class.new }

  before do
    account.make_current
  end

  describe '#initialize' do
    it 'sets account from Account.current' do
      expect(service.instance_variable_get(:@account)).to eq(account)
    end
  end

  describe '#call' do
    it 'returns hash with channels array' do
      result = service.call
      expect(result).to have_key(:channels)
      expect(result[:channels]).to be_an(Array)
    end

    it 'returns all channel types per API contract (slack, ms_teams, support_portal)' do
      result = service.call
      channel_types = result[:channels].map { |c| c[:type] }
      expect(channel_types).to contain_exactly('slack', 'ms_teams', 'support_portal')
    end

    it 'returns slack with correct structure (multi_instance true, installed and instances)' do
      result = service.call
      slack = result[:channels].find { |c| c[:type] == 'slack' }
      expect(slack).to be_present
      expect(slack[:multi_instance]).to be true
      expect(slack[:installed]).to be_in([true, false])
      expect(slack[:va_enabled]).to be_in([true, false])
      expect(slack[:instances]).to be_an(Array)
    end

    it 'returns ms_teams with correct structure (multi_instance false, installed and instances)' do
      result = service.call
      ms_teams = result[:channels].find { |c| c[:type] == 'ms_teams' }
      expect(ms_teams).to be_present
      expect(ms_teams[:multi_instance]).to be false
      expect(ms_teams[:installed]).to be_in([true, false])
      expect(ms_teams[:va_enabled]).to be_in([true, false])
      expect(ms_teams[:instances]).to be_an(Array)
    end

    it 'creates channel handlers with correct arguments' do
      [ServiceBot::AiAgent::Channel::Slack, ServiceBot::AiAgent::Channel::Msteams, ServiceBot::AiAgent::Channel::SupportPortal].each do |klass|
        expect(klass).to receive(:new).with(account, instance_of(Hash), instance_of(Hash)).and_call_original
      end
      service.call
    end
  end

  describe '#channel_instances' do
    let(:mock_handler) do
      instance_double(ServiceBot::AiAgent::Channel::SupportPortal,
                      build_instances_detail: [{ id: '1', name: 'Portal 1' }])
    end

    before do
      allow(ServiceBot::AiAgent::Channel::Slack).to receive(:new).and_return(instance_double('Slack', build_instances_detail: []))
      allow(ServiceBot::AiAgent::Channel::Msteams).to receive(:new).and_return(instance_double('Msteams', build_instances_detail: []))
      allow(ServiceBot::AiAgent::Channel::SupportPortal).to receive(:new).and_return(mock_handler)
    end

    context 'with valid channel_type' do
      it 'returns instances for support_portal' do
        result = service.channel_instances('support_portal')
        expect(result).to eq(instances: [{ id: '1', name: 'Portal 1' }])
      end
    end

    context 'with lowercase channel_type from URL (slack)' do
      let(:mock_slack) do
        instance_double(ServiceBot::AiAgent::Channel::Slack,
                        build_instances_detail: [{ id: 'W123', name: 'Workspace' }])
      end

      before do
        allow(ServiceBot::AiAgent::Channel::Slack).to receive(:new).and_return(mock_slack)
      end

      it 'resolves to SLACK handler via upcase fallback' do
        result = service.channel_instances('slack')
        expect(result).to eq(instances: [{ id: 'W123', name: 'Workspace' }])
      end
    end

    context 'with invalid channel_type' do
      it 'returns empty instances array' do
        result = service.channel_instances('invalid_channel')
        expect(result).to eq(instances: [])
      end
    end

    context 'with symbol channel_type' do
      it 'converts to string and returns instances' do
        result = service.channel_instances(:support_portal)
        expect(result).to eq(instances: [{ id: '1', name: 'Portal 1' }])
      end
    end
  end

  describe 'channel_mappings_cache with real data' do
    let(:portal) { account.main_portal }
    let!(:active_agent) do
      AiAgent.create!(
        account_id: account.id, agent_id: 900, name: 'Cache Test Agent',
        status: :active, agent_type: :chat, usage_state: :active
      )
    end
    let!(:mapping) do
      AiAgentChannelMapping.create!(
        account_id: account.id, ai_agent_id: active_agent.id,
        channel: :support_portal, channel_instance_id: portal.id.to_s, status: :active
      )
    end

    it 'groups mappings by channel enum value and channel_instance_id' do
      cache = service.send(:channel_mappings_cache)
      key = ['support_portal', portal.id.to_s]
      expect(cache[key]).to include(mapping)
    end

    context 'with uppercase enum channel (SLACK)' do
      let!(:slack_mapping) do
        AiAgentChannelMapping.create!(
          account_id: account.id, ai_agent_id: active_agent.id,
          channel: :SLACK, channel_instance_id: 'W123', status: :active
        )
      end

      it 'uses uppercase enum value as cache key' do
        cache = service.send(:channel_mappings_cache)
        expect(cache[%w[SLACK W123]]).to include(slack_mapping)
        expect(cache[%w[slack W123]]).to be_nil
      end
    end

    it 'indexes active agents by id' do
      cache = service.send(:ai_agents_cache)
      expect(cache[active_agent.id]).to eq(active_agent)
    end
  end

  describe 'filtering' do
    it 'excludes mappings for inactive agents' do
      mappings_relation = double('mappings_relation')
      joined_relation = double('joined_relation')
      merged_relation = double('merged_relation')
      allow(account).to receive(:ai_agent_channel_mappings).and_return(mappings_relation)
      allow(mappings_relation).to receive(:joins).with(:ai_agent).and_return(joined_relation)
      allow(joined_relation).to receive(:merge).with(AiAgent.active).and_return(merged_relation)
      allow(merged_relation).to receive(:group_by).and_return({})

      allow(account).to receive_message_chain(:ai_agents, :active, :index_by).and_return({})

      service.call
      expect(mappings_relation).to have_received(:joins).with(:ai_agent)
    end

    it 'only includes active agents in cache' do
      allow(account).to receive_message_chain(:ai_agent_channel_mappings, :joins, :merge, :group_by).and_return({})

      agents_relation = double('agents_relation')
      active_relation = double('active_relation')
      allow(account).to receive(:ai_agents).and_return(agents_relation)
      allow(agents_relation).to receive(:active).and_return(active_relation)
      allow(active_relation).to receive(:index_by).and_return({})

      service.call
      expect(agents_relation).to have_received(:active)
    end
  end
end
