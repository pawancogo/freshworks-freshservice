# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::TestingChannelManager, type: :unit do
  let(:params) { { testing_group: { channel_name: 'VA Test Channel', users: %w[user1 user2] } } }
  let(:testing_group) { { channel_id: nil, channel_name: nil, users: %w[user1 user2] } }
  let(:mock_channel) { double(status: 201, body: { 'data' => { 'item' => { 'id' => 'gchat_channel_123' } } }) }
  let(:service) { described_class.new(params, testing_group) }

  before do
    allow(ServiceBot::Gchat::Collaboration::CreateGroup).to receive(:new).and_return(double(call: mock_channel))
    allow(ServiceBot::Gchat::TestingUserManager).to receive(:new).and_return(double(call: true))
    allow_any_instance_of(ServiceBot::Services::TestingConfigService).to receive(:set_channel_to_cache)
  end

  describe 'GCHAT' do
    it 'equals gchat' do
      expect(described_class::GCHAT).to eq('gchat')
    end
  end

  describe '#call' do
    it 'creates channel, updates testing group, caches channel, adds users, and returns testing_group' do
      result = service.call

      expect(testing_group[:channel_name]).to eq('VA Test Channel')
      expect(testing_group[:channel_id]).to eq('gchat_channel_123')
      expect(result).to eq(testing_group)
    end

    it 'calls set_channel_to_cache with the new channel id' do
      testing_config = instance_double(ServiceBot::Services::TestingConfigService)
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).with(
        params: { channel_type: 'gchat' }
      ).and_return(testing_config)
      allow(testing_config).to receive(:set_channel_to_cache)

      service.call

      expect(testing_config).to have_received(:set_channel_to_cache).with('gchat_channel_123')
    end

    it 'calls add_users_to_channel with the new channel id and user ids' do
      user_manager = instance_double(ServiceBot::Gchat::TestingUserManager, call: true)
      expect(ServiceBot::Gchat::TestingUserManager).to receive(:new).with(
        'gchat_channel_123', %w[user1 user2]
      ).and_return(user_manager)

      service.call

      expect(user_manager).to have_received(:call)
    end
  end

  describe '#create_channel (private)' do
    context 'when channel creation succeeds' do
      it 'does not raise an error' do
        expect { service.send(:create_channel) }.not_to raise_error
      end

      it 'calls CreateGroup with correct channel_params' do
        expect(ServiceBot::Gchat::Collaboration::CreateGroup).to receive(:new).with(
          { realm_channel_name: 'VA Test Channel', tool: 'gchat' }
        ).and_return(double(call: mock_channel))

        service.send(:create_channel)
      end
    end

    context 'when channel creation fails (non-201 status)' do
      let(:failed_channel) { double(status: 500, body: {}) }

      before do
        allow(ServiceBot::Gchat::Collaboration::CreateGroup).to receive(:new).and_return(double(call: failed_channel))
      end

      it 'raises a StandardError' do
        expect { service.send(:create_channel) }.to raise_error(StandardError, 'Failed to create GChat test channel')
      end
    end

    context 'when channel response is nil' do
      before do
        allow(ServiceBot::Gchat::Collaboration::CreateGroup).to receive(:new).and_return(double(call: nil))
      end

      it 'raises a StandardError' do
        expect { service.send(:create_channel) }.to raise_error(StandardError, 'Failed to create GChat test channel')
      end
    end
  end

  describe '#channel_created? (private)' do
    it 'returns true when status is 201' do
      service.instance_variable_set(:@channel, mock_channel)
      expect(service.send(:channel_created?)).to be true
    end

    it 'returns false when status is not 201' do
      service.instance_variable_set(:@channel, double(status: 400))
      expect(service.send(:channel_created?)).to be false
    end

    it 'returns nil when channel is nil' do
      service.instance_variable_set(:@channel, nil)
      expect(service.send(:channel_created?)).to be_nil
    end
  end

  describe '#new_channel_id (private)' do
    it 'extracts channel id from response body' do
      service.instance_variable_set(:@channel, mock_channel)
      expect(service.send(:new_channel_id)).to eq('gchat_channel_123')
    end

    it 'returns nil when channel is nil' do
      service.instance_variable_set(:@channel, nil)
      expect(service.send(:new_channel_id)).to be_nil
    end

    it 'is memoized' do
      service.instance_variable_set(:@channel, mock_channel)
      first = service.send(:new_channel_id)
      second = service.send(:new_channel_id)
      expect(first).to equal(second)
    end
  end

  describe '#update_testing_group_details (private)' do
    before do
      service.instance_variable_set(:@channel, mock_channel)
    end

    it 'sets channel_name from params' do
      service.send(:update_testing_group_details)
      expect(testing_group[:channel_name]).to eq('VA Test Channel')
    end

    it 'sets channel_id from new_channel_id' do
      service.send(:update_testing_group_details)
      expect(testing_group[:channel_id]).to eq('gchat_channel_123')
    end
  end

  describe '#channel_name_from_params (private)' do
    it 'returns channel_name from testing_group params' do
      expect(service.send(:channel_name_from_params)).to eq('VA Test Channel')
    end

    it 'returns nil when testing_group key is absent' do
      svc = described_class.new({}, testing_group)
      expect(svc.send(:channel_name_from_params)).to be_nil
    end

    it 'is memoized' do
      first = service.send(:channel_name_from_params)
      second = service.send(:channel_name_from_params)
      expect(first).to equal(second)
    end
  end

  describe '#testing_config_service (private)' do
    it 'creates a TestingConfigService with gchat channel_type' do
      expect(ServiceBot::Services::TestingConfigService).to receive(:new).with(
        params: { channel_type: 'gchat' }
      ).and_call_original

      service.send(:testing_config_service)
    end

    it 'is memoized' do
      first = service.send(:testing_config_service)
      second = service.send(:testing_config_service)
      expect(first).to equal(second)
    end
  end
end
