# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Slack::TestingChannelManager do
  let(:params) { { testing_group: { channel_name: 'Test Channel', users: %w[user1 user2] } } }
  let(:testing_group) { { channel_id: nil, users: [] } }
  let(:mock_channel) { double(status: 201, body: { 'data' => { 'item' => { 'id' => 'new_channel_id' } } }) }
  let(:whitelist_response) { double(success?: true) }
  let(:service) { described_class.new(params, testing_group, 'ABCD1234') }
  let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

  before do
    allow(ServiceBot::Slack::Collaboration::CreateGroupWithUsers).to receive(:new).and_return(double(call: mock_channel))
    allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: whitelist_response))
    allow(ServiceBot::Slack::TestingUserManager).to receive(:new).and_return(double(call: true))
    allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:set_channel_to_cache)
  end

  describe '#call' do
    it 'executes all steps in order' do
      allow(service).to receive(:create_channel) { service.instance_variable_set(:@channel, mock_channel) }
      allow(service).to receive(:whitelist_channel)
      allow(service).to receive(:update_testing_group_details)
      allow(service).to receive(:add_users_to_slack)
      expect(service).to receive(:create_channel).ordered
      expect(service).to receive(:whitelist_channel).ordered
      expect(service).to receive(:update_testing_group_details).ordered
      expect(service).to receive(:add_users_to_slack).ordered
      service.call
    end
  end

  describe '#create_channel' do
    context 'when channel creation succeeds' do
      it 'does not raise an error' do
        allow(service).to receive(:channel_created?).and_return(true)
        expect { service.send(:create_channel) }.not_to raise_error
      end
    end

    context 'when channel creation fails' do
      it 'calls handle_channel_creation_errors with platform slack' do
        failed_channel = double(status: 409, body: { 'error_type' => 'RESOURCE_ALREADY_EXISTS' })
        allow(ServiceBot::Slack::Collaboration::CreateGroupWithUsers).to receive(:new).and_return(double(call: failed_channel))
        allow(service).to receive(:channel_created?).and_return(false)

        expect(service).to receive(:handle_channel_creation_errors).with(failed_channel, platform: :slack)
        expect { service.send(:create_channel) }.not_to raise_error
      end
    end
  end

  describe '#whitelist_channel' do
    before do
      allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: whitelist_response))
      allow(service).to receive(:new_channel_id).and_return('new_channel_id')
    end

    it 'whitelists the channel successfully' do
      expect { service.send(:whitelist_channel) }.not_to raise_error
    end

    it 'raises a CustomError if whitelisting fails' do
      allow(whitelist_response).to receive(:success?).and_return(false)
      expect { service.send(:whitelist_channel) }.to raise_error(ServiceBot::AiAgent::Errors::CustomError) do |err|
        expect(err.code).to eq('WHITELIST_FAILED')
        expect(err.status).to eq(:unprocessable_entity)
      end
    end
  end

  describe '#update_testing_group_details' do
    it 'updates testing group with the correct values' do
      allow(service).to receive(:new_channel_id).and_return('new_channel_id')
      service.send(:update_testing_group_details)
      expect(testing_group[:channel_id]).to eq('new_channel_id')
      expect(testing_group[:channel_name]).to eq('Test Channel')
    end
  end

  describe '#add_users_to_slack' do
    it 'calls TestingUserManager with correct parameters' do
      expect(ServiceBot::Slack::TestingUserManager).to receive(:new).with('new_channel_id', %w[user1 user2], 'ABCD1234').and_return(double(call: true))
      service.send(:add_users_to_slack, 'new_channel_id', %w[user1 user2])
    end
  end
end
