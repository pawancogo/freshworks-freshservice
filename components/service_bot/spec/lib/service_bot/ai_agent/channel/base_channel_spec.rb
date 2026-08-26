# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::Channel::BaseChannel, type: :unit do
  let(:account) { Account.current }
  let(:channel_mappings_cache) { {} }
  let(:ai_agents_cache) { {} }

  let(:channel_handler) do
    described_class.new(account, channel_mappings_cache, ai_agents_cache)
  end

  before do
    account.make_current
  end

  describe 'LOG_TAG constant' do
    it 'has correct value' do
      expect(described_class::LOG_TAG).to eq('[AiAgentChannel]')
    end
  end

  describe '#initialize' do
    it 'sets account' do
      expect(channel_handler.instance_variable_get(:@account)).to eq(account)
    end

    it 'sets channel_mappings_cache' do
      expect(channel_handler.instance_variable_get(:@channel_mappings_cache)).to eq(channel_mappings_cache)
    end

    it 'sets ai_agents_cache' do
      expect(channel_handler.instance_variable_get(:@ai_agents_cache)).to eq(ai_agents_cache)
    end

    it 'initializes users_cache as empty hash' do
      expect(channel_handler.instance_variable_get(:@users_cache)).to eq({})
    end
  end

  describe '#build_channel' do
    before do
      allow(channel_handler).to receive(:channel_type).and_return('test_channel')
      allow(channel_handler).to receive(:multi_instance?).and_return(false)
      allow(channel_handler).to receive(:installed?).and_return(true)
      allow(channel_handler).to receive(:instances).and_return([])
    end

    it 'returns hash with type' do
      result = channel_handler.build_channel
      expect(result[:type]).to eq('test_channel')
    end

    it 'returns hash with multi_instance' do
      result = channel_handler.build_channel
      expect(result[:multi_instance]).to be false
    end

    it 'returns hash with installed boolean' do
      result = channel_handler.build_channel
      expect(result[:installed]).to be true
    end

    it 'returns va_enabled as false by default' do
      result = channel_handler.build_channel
      expect(result[:va_enabled]).to be false
    end

    context 'when not installed' do
      before do
        allow(channel_handler).to receive(:installed?).and_return(false)
      end

      it 'returns installed as false' do
        result = channel_handler.build_channel
        expect(result[:installed]).to be false
      end

      it 'returns empty instances array' do
        result = channel_handler.build_channel
        expect(result[:instances]).to eq([])
      end

      it 'returns va_enabled as false' do
        result = channel_handler.build_channel
        expect(result[:va_enabled]).to be false
      end
    end

    context 'when installed with instances' do
      let(:mock_instance) { double('Instance') }

      before do
        allow(channel_handler).to receive(:instances).and_return([mock_instance])
        allow(channel_handler).to receive(:instance_id).with(mock_instance).and_return('123')
        allow(channel_handler).to receive(:instance_name).with(mock_instance).and_return('Test Instance')
        allow(channel_handler).to receive(:instance_display_name).with(mock_instance).and_return('Test Instance Display')
      end

      it 'returns instances with deployment info' do
        result = channel_handler.build_channel
        expect(result[:instances].size).to eq(1)
        expect(result[:instances].first[:id]).to eq('123')
        expect(result[:instances].first[:name]).to eq('Test Instance')
      end
    end
  end

  describe '#build_instances_detail' do
    let(:mock_instance) { double('Instance') }

    before do
      allow(channel_handler).to receive(:channel_type).and_return('test_channel')
      allow(channel_handler).to receive(:installed?).and_return(true)
      allow(channel_handler).to receive(:instances).and_return([mock_instance])
      allow(channel_handler).to receive(:instance_id).with(mock_instance).and_return('123')
      allow(channel_handler).to receive(:instance_name).with(mock_instance).and_return('Test Instance')
      allow(channel_handler).to receive(:instance_display_name).with(mock_instance).and_return('Test Instance Display')
    end

    it 'returns array of instance details' do
      result = channel_handler.build_instances_detail
      expect(result).to be_an(Array)
      expect(result.size).to eq(1)
    end

    it 'includes instance id and name' do
      result = channel_handler.build_instances_detail.first
      expect(result[:id]).to eq('123')
      expect(result[:name]).to eq('Test Instance')
    end

    it 'includes deployment info' do
      result = channel_handler.build_instances_detail.first
      expect(result[:deployments]).to be_present
    end

    it 'calls prefetch_testing_users for detail mode' do
      expect(channel_handler).to receive(:prefetch_testing_users)
      channel_handler.build_instances_detail
    end
  end

  describe '#build_instances (private)' do
    before do
      allow(channel_handler).to receive(:channel_type).and_return('test_channel')
    end

    context 'when an error occurs during instance building' do
      before do
        allow(channel_handler).to receive(:installed?).and_return(true)
        allow(channel_handler).to receive(:instances).and_raise(StandardError.new('instance fetch failed'))
      end

      it 'returns empty array' do
        result = channel_handler.build_channel
        expect(result[:instances]).to eq([])
      end

      it 'logs a warning' do
        expect(Rails.logger).to receive(:warn).with(a_string_including('Error building instances', 'test_channel'))
        channel_handler.build_channel
      end
    end
  end

  describe '#va_enabled_flag (private)' do
    before do
      allow(channel_handler).to receive(:channel_type).and_return('test_channel')
      allow(channel_handler).to receive(:installed?).and_return(true)
    end

    context 'when va_enabled? raises an error' do
      before do
        allow(channel_handler).to receive(:va_enabled?).and_raise(StandardError.new('va check failed'))
      end

      it 'returns false' do
        expect(channel_handler.send(:va_enabled_flag)).to be false
      end

      it 'logs a warning' do
        expect(Rails.logger).to receive(:warn).with(a_string_including('Error checking va_enabled', 'test_channel'))
        channel_handler.send(:va_enabled_flag)
      end
    end
  end

  describe '#installed_flag (private)' do
    before do
      allow(channel_handler).to receive(:channel_type).and_return('test_channel')
    end

    context 'when installed? raises an error' do
      before do
        allow(channel_handler).to receive(:installed?).and_raise(StandardError.new('connection timeout'))
      end

      it 'returns false' do
        result = channel_handler.send(:installed_flag)
        expect(result).to be false
      end

      it 'logs a warning' do
        expect(Rails.logger).to receive(:warn).with(a_string_including('Error checking installation', 'test_channel'))
        channel_handler.send(:installed_flag)
      end
    end
  end

  describe '#build_deployment' do
    before do
      allow(channel_handler).to receive(:channel_type).and_return('support_portal')
    end

    context 'with summary mode' do
      let(:ai_agent) { double('AiAgent', agent_id: 42, name: 'Test Agent') }
      let(:mapping) do
        double('Mapping',
               deployment_status: 'deployed',
               testing_mode: false,
               ai_agent_id: 1)
      end
      let(:ai_agents_cache) { { 1 => ai_agent } }

      it 'returns mapping deployment status' do
        result = channel_handler.send(:build_deployment, mapping, mode: :summary)
        expect(result[:status]).to eq('deployed')
      end

      it 'returns testing_mode' do
        result = channel_handler.send(:build_deployment, mapping, mode: :summary)
        expect(result[:testing_mode]).to be false
      end

      it 'includes agent info' do
        result = channel_handler.send(:build_deployment, mapping, mode: :summary)
        expect(result[:agent]).to eq(id: '42', name: 'Test Agent')
      end

      it 'does not include mapping id in summary mode' do
        result = channel_handler.send(:build_deployment, mapping, mode: :summary)
        expect(result).not_to have_key(:id)
      end
    end

    context 'with detail mode and testing_mode enabled' do
      let(:ai_agent) { double('AiAgent', agent_id: 42, name: 'Test Agent') }
      let(:mapping) do
        double('Mapping',
               id: 1,
               deployment_status: 'deployed_with_testing',
               testing_mode: true,
               testing_group: { users: [101, 102] },
               launched_channels: [],
               ai_agent_id: 1)
      end
      let(:ai_agents_cache) { { 1 => ai_agent } }

      before do
        channel_handler.instance_variable_set(:@users_cache, {})
      end

      it 'includes mapping id' do
        result = channel_handler.send(:build_deployment, mapping, mode: :detail)
        expect(result[:id]).to eq(1)
      end

      it 'includes testing_group' do
        result = channel_handler.send(:build_deployment, mapping, mode: :detail)
        expect(result).to have_key(:testing_group)
      end

      context 'when mapping has launched_channels' do
        let(:mapping) do
          double('Mapping',
                 id: 1,
                 deployment_status: 'deployed_with_testing',
                 testing_mode: true,
                 testing_group: { users: [101, 102] },
                 launched_channels: %w[CH1 CH2],
                 ai_agent_id: 1)
        end

        it 'includes launched_channels in the result' do
          result = channel_handler.send(:build_deployment, mapping, mode: :detail)
          expect(result[:launched_channels]).to eq(%w[CH1 CH2])
        end
      end

      context 'when mapping is active (self-heal whitelisting)' do
        let(:ensure_service) { instance_double(ServiceBot::AiAgent::Services::WhitelistEnsureService, call: nil) }
        let(:mapping) do
          double('Mapping',
                 id: 1,
                 deployment_status: 'deployed',
                 testing_mode: false,
                 launched_channels: %w[CH1],
                 ai_agent_id: 1,
                 active?: true)
        end

        before do
          allow(ServiceBot::AiAgent::Services::WhitelistEnsureService).to receive(:new).and_return(ensure_service)
        end

        it 're-publishes whitelisting via WhitelistEnsureService' do
          channel_handler.send(:build_deployment, mapping, mode: :detail)
          expect(ServiceBot::AiAgent::Services::WhitelistEnsureService).to have_received(:new).with(mapping: mapping)
          expect(ensure_service).to have_received(:call)
        end
      end

      context 'when mapping is inactive (draft / agent archived)' do
        let(:mapping) do
          double('Mapping',
                 id: 1,
                 deployment_status: 'undeployed',
                 testing_mode: false,
                 launched_channels: %w[CH1],
                 ai_agent_id: 1,
                 active?: false)
        end

        before do
          allow(ServiceBot::AiAgent::Services::WhitelistEnsureService).to receive(:new)
        end

        it 'does not re-publish whitelisting' do
          channel_handler.send(:build_deployment, mapping, mode: :detail)
          expect(ServiceBot::AiAgent::Services::WhitelistEnsureService).not_to have_received(:new)
        end
      end
    end

    context 'with detail mode and testing_mode disabled' do
      let(:ai_agent) { double('AiAgent', agent_id: 42, name: 'Test Agent') }
      let(:mapping) do
        double('Mapping',
               id: 1,
               deployment_status: 'deployed',
               testing_mode: false,
               launched_channels: [],
               ai_agent_id: 1)
      end
      let(:ai_agents_cache) { { 1 => ai_agent } }

      it 'does not include testing_group' do
        result = channel_handler.send(:build_deployment, mapping, mode: :detail)
        expect(result).not_to have_key(:testing_group)
      end

      it 'includes mapping id' do
        result = channel_handler.send(:build_deployment, mapping, mode: :detail)
        expect(result[:id]).to eq(1)
      end
    end
  end

  describe '#build_deployments (private)' do
    before do
      allow(channel_handler).to receive(:channel_type).and_return('support_portal')
    end

    context 'with non-empty mappings' do
      let(:ai_agent) { double('AiAgent', agent_id: 42, name: 'Test Agent') }
      let(:ai_agents_cache) { { 1 => ai_agent } }
      let(:mapping) do
        double('Mapping',
               active?: true,
               deployed_at: Time.current,
               deployment_status: 'deployed',
               testing_mode: false,
               ai_agent_id: 1)
      end

      it 'sorts and builds deployment for each mapping' do
        result = channel_handler.send(:build_deployments, [mapping], mode: :summary)
        expect(result.size).to eq(1)
        expect(result.first[:status]).to eq('deployed')
      end
    end
  end

  describe '#agent_info (private)' do
    before do
      allow(channel_handler).to receive(:channel_type).and_return('support_portal')
    end

    context 'when agent is not in cache' do
      let(:ai_agents_cache) { {} }
      let(:mapping) { double('Mapping', ai_agent_id: 999) }

      it 'returns nil' do
        result = channel_handler.send(:agent_info, mapping)
        expect(result).to be_nil
      end
    end
  end

  describe '#channel_mappings' do
    let(:mapping) { double('Mapping') }
    let(:channel_mappings_cache) { { %w[support_portal 123] => [mapping] } }

    before do
      allow(channel_handler).to receive(:channel_type).and_return(:support_portal)
    end

    it 'normalizes keys to strings for lookup' do
      result = channel_handler.send(:channel_mappings, 123)
      expect(result).to eq([mapping])
    end

    it 'returns empty array when no mappings found' do
      result = channel_handler.send(:channel_mappings, 'non_existent')
      expect(result).to eq([])
    end
  end

  describe '#sorted_mappings' do
    let(:deployed_at_old) { Time.current - 2.days }
    let(:deployed_at_new) { Time.current - 1.day }

    let(:active_mapping_old) do
      double('Mapping', active?: true, deployed_at: deployed_at_old)
    end
    let(:active_mapping_new) do
      double('Mapping', active?: true, deployed_at: deployed_at_new)
    end
    let(:inactive_mapping) do
      double('Mapping', active?: false, deployed_at: deployed_at_old)
    end

    it 'sorts active mappings before inactive' do
      mappings = [inactive_mapping, active_mapping_old]
      result = channel_handler.send(:sorted_mappings, mappings)
      expect(result.first).to eq(active_mapping_old)
    end

    it 'sorts by deployed_at descending within same status' do
      mappings = [active_mapping_old, active_mapping_new]
      result = channel_handler.send(:sorted_mappings, mappings)
      expect(result.first).to eq(active_mapping_new)
    end

    it 'handles nil deployed_at' do
      mapping_nil_date = double('Mapping', active?: true, deployed_at: nil)
      mappings = [mapping_nil_date, active_mapping_new]
      result = channel_handler.send(:sorted_mappings, mappings)
      expect(result.first).to eq(active_mapping_new)
    end
  end

  describe '#prefetch_testing_users' do
    let(:user1) { create_dummy_customer }
    let(:user2) { create_dummy_customer }
    let(:mapping_with_testing) do
      double('Mapping',
             testing_mode: true,
             channel: 'support_portal',
             testing_group: { users: [user1.id, user2.id] })
    end
    let(:mapping_without_testing) do
      double('Mapping',
             testing_mode: false,
             channel: 'support_portal',
             testing_group: nil)
    end
    let(:channel_mappings_cache) do
      {
        %w[support_portal 1] => [mapping_with_testing],
        %w[support_portal 2] => [mapping_without_testing]
      }
    end

    before do
      allow(channel_handler).to receive(:channel_type).and_return('support_portal')
    end

    it 'prefetches users for mappings with testing_mode' do
      channel_handler.send(:prefetch_testing_users)
      users_cache = channel_handler.instance_variable_get(:@users_cache)
      expect(users_cache[user1.id]).to eq(user1)
      expect(users_cache[user2.id]).to eq(user2)
      expect(users_cache.size).to eq([user1.id, user2.id].uniq.size)
    end

    it 'does not query when no testing users' do
      allow(channel_handler).to receive(:channel_type).and_return('SLACK')
      expect(account.all_users).not_to receive(:where)
      channel_handler.send(:prefetch_testing_users)
    end

    context 'with uppercase enum channel values matching channel_type' do
      let(:slack_testing_mapping) do
        double('Mapping',
               testing_mode: true,
               channel: 'SLACK',
               testing_group: { users: [user1.id] })
      end
      let(:channel_mappings_cache) do
        { %w[SLACK WS1] => [slack_testing_mapping] }
      end

      before do
        allow(channel_handler).to receive(:channel_type).and_return('SLACK')
      end

      it 'matches uppercase enum to uppercase channel_type directly' do
        channel_handler.send(:prefetch_testing_users)
        users_cache = channel_handler.instance_variable_get(:@users_cache)
        expect(users_cache[user1.id]).to eq(user1)
      end
    end
  end

  describe '#extract_user_ids' do
    context 'with symbol keys' do
      let(:mapping) { double('Mapping', testing_group: { users: [1, 2, 3] }) }

      it 'extracts user ids' do
        result = channel_handler.send(:extract_user_ids, mapping)
        expect(result).to eq([1, 2, 3])
      end
    end

    context 'with string keys' do
      let(:mapping) { double('Mapping', testing_group: { 'users' => [4, 5, 6] }) }

      it 'extracts user ids using indifferent access' do
        result = channel_handler.send(:extract_user_ids, mapping)
        expect(result).to eq([4, 5, 6])
      end
    end

    context 'with nil testing_group' do
      let(:mapping) { double('Mapping', testing_group: nil) }

      it 'returns empty array' do
        result = channel_handler.send(:extract_user_ids, mapping)
        expect(result).to eq([])
      end
    end
  end

  describe '#build_testing_group' do
    let(:user) { create_dummy_customer }

    before do
      channel_handler.instance_variable_set(:@users_cache, { user.id => user })
    end

    context 'with symbol keys' do
      let(:mapping) { double('Mapping', testing_group: { users: [user.id] }) }

      it 'returns users from cache' do
        result = channel_handler.send(:build_testing_group, mapping)
        expect(result[:users].first[:id]).to eq(user.id)
      end
    end

    context 'with string keys' do
      let(:mapping) { double('Mapping', testing_group: { 'users' => [user.id] }) }

      it 'handles string keys with indifferent access' do
        result = channel_handler.send(:build_testing_group, mapping)
        expect(result[:users].first[:id]).to eq(user.id)
      end
    end

    context 'with nil testing_group' do
      let(:mapping) { double('Mapping', testing_group: nil) }

      it 'returns empty users array' do
        result = channel_handler.send(:build_testing_group, mapping)
        expect(result).to eq({ users: [] })
      end
    end

    context 'with channels present in testing_group' do
      let(:channels) { [{ id: 'CH1', channel_name: 'test-channel' }] }
      let(:mapping) { double('Mapping', testing_group: { users: [], channels: channels }) }

      it 'includes channels in the result' do
        result = channel_handler.send(:build_testing_group, mapping)
        expect(result[:channels].map(&:symbolize_keys)).to eq(channels)
      end
    end

    context 'with empty users array' do
      let(:mapping) { double('Mapping', testing_group: { users: [] }) }

      it 'returns empty users array' do
        result = channel_handler.send(:build_testing_group, mapping)
        expect(result).to eq({ users: [] })
      end
    end

    context 'when testing_group includes channels' do
      let(:channel_refs) { [{ id: 'C1', channel_name: 'general' }] }
      let(:mapping) { double('Mapping', testing_group: { users: [user.id], channels: channel_refs }) }

      it 'includes channels in the result' do
        result = channel_handler.send(:build_testing_group, mapping)
        expect(result[:channels].map(&:symbolize_keys)).to eq(channel_refs)
      end
    end
  end

  describe '#build_profile_url (private)' do
    context 'when avatar_url_with_expiry raises' do
      let(:user) { double('User', id: 1) }

      before do
        allow(user).to receive(:avatar_url_with_expiry).and_raise(StandardError.new('S3 timeout'))
        allow(Rails.logger).to receive(:debug)
      end

      it 'returns nil' do
        result = channel_handler.send(:build_profile_url, user)
        expect(result).to be_nil
      end

      it 'logs a debug message' do
        channel_handler.send(:build_profile_url, user)
        expect(Rails.logger).to have_received(:debug)
          .with(a_string_including('[AiAgentChannel]', 'Failed to build profile URL', 'S3 timeout'))
      end
    end
  end

  describe '#log_warn' do
    before do
      allow(channel_handler).to receive(:channel_type).and_return('test_channel')
    end

    it 'logs warning with context, channel type, and backtrace' do
      error = StandardError.new('test error')
      error.set_backtrace(%w[line1 line2 line3 line4 line5 line6])

      expect(Rails.logger).to receive(:warn).with(
        a_string_including('[AiAgentChannel]', 'Test context', 'test_channel', 'test error', 'line1')
      )

      channel_handler.send(:log_warn, 'Test context', error)
    end

    it 'handles errors without backtrace' do
      error = StandardError.new('test error')

      expect(Rails.logger).to receive(:warn)
      expect { channel_handler.send(:log_warn, 'Test context', error) }.not_to raise_error
    end
  end

  describe 'abstract methods' do
    it 'raises NotImplementedError for channel_type' do
      expect { channel_handler.send(:channel_type) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for installed?' do
      expect { channel_handler.send(:installed?) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for instances' do
      expect { channel_handler.send(:instances) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for instance_id' do
      expect { channel_handler.send(:instance_id, nil) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for instance_name' do
      expect { channel_handler.send(:instance_name, nil) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for instance_display_name' do
      expect { channel_handler.send(:instance_display_name, nil) }.to raise_error(NotImplementedError)
    end
  end

  describe '#multi_instance?' do
    it 'defaults to false' do
      expect(channel_handler.send(:multi_instance?)).to be false
    end
  end
end
