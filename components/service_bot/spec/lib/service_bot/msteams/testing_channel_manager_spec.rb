# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Msteams::TestingChannelManager, type: :unit do
  let(:params) { { testing_group: { channel_name: 'Test Channel', realm_team_id: '12345', users: %w[user1 user2] } } }
  let(:testing_group) { { channel_id: nil, users: [] } }
  let(:mock_channel) { double(status: 201, body: { 'data' => { 'item' => { 'id' => 'new_channel_id' } } }) }
  let(:whitelist_response) { double(success?: true) }
  let(:service) { described_class.new(params, testing_group) }

  before do
    allow(ServiceBot::Msteams::Collaboration::CreateGroup).to receive(:new).and_return(double(call: mock_channel))
    allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: whitelist_response))
    allow(ServiceBot::Msteams::Collaboration::AddBotToGroupParent).to receive(:new).and_return(double(call: true))
    allow(ServiceBot::Msteams::TestingUserManager).to receive(:new).and_return(double(call: true))
  end

  describe '#call' do
    it 'executes all steps in order' do
      mock_channel = double(status: 201, body: { 'data' => { 'item' => { 'id' => 'new_channel_id' } } })
      allow(service).to receive(:create_channel) { service.instance_variable_set(:@channel, mock_channel) }
      allow(service).to receive(:add_bot_to_parent)
      allow(service).to receive(:whitelist_channel)
      allow(service).to receive(:update_testing_group_details)
      allow(service).to receive(:add_users_to_channel)
      expect(service).to receive(:add_bot_to_parent).ordered
      expect(service).to receive(:create_channel).ordered
      expect(service).to receive(:whitelist_channel).ordered
      expect(service).to receive(:update_testing_group_details).ordered
      expect(service).to receive(:add_users_to_channel).ordered
      service.call
    end

    it 'forwards the testing-group users from params to TestingUserManager' do
      allow(service).to receive(:new_channel_id).and_return('new_channel_id')
      expect(ServiceBot::Msteams::TestingUserManager).to receive(:new)
        .with('new_channel_id', %w[user1 user2])
        .and_return(double(call: true))
      service.call
    end

    context 'when params do not carry users but @testing_group already has them' do
      let(:params) { { testing_group: { channel_name: 'Test Channel', realm_team_id: '12345' } } }
      let(:testing_group) { { channel_id: nil, users: %w[existing_user] } }

      it 'falls back to @testing_group[:users]' do
        allow(service).to receive(:new_channel_id).and_return('new_channel_id')
        expect(ServiceBot::Msteams::TestingUserManager).to receive(:new)
          .with('new_channel_id', %w[existing_user])
          .and_return(double(call: true))
        service.call
      end
    end

    context 'when no users are configured anywhere' do
      let(:params) { { testing_group: { channel_name: 'Test Channel', realm_team_id: '12345' } } }
      let(:testing_group) { {} }

      it 'still invokes TestingUserManager (which is a no-op for empty users)' do
        allow(service).to receive(:new_channel_id).and_return('new_channel_id')
        expect(ServiceBot::Msteams::TestingUserManager).to receive(:new)
          .with('new_channel_id', [])
          .and_return(double(call: true))
        service.call
      end
    end
  end

  describe '#create_channel' do
    context 'when channel creation fails' do
      it 'raises an error' do
        allow(service).to receive(:channel_created?).and_return(false)
        expect { service.send(:create_channel) }.to raise_error(StandardError, "Failed to Create Channel")
      end
    end

    context 'when channel creation succeeds' do
      it 'does not raise an error' do
        allow(service).to receive(:channel_created?).and_return(true)
        expect { service.send(:create_channel) }.not_to raise_error
      end
    end
  end

  describe '#whitelist_channel' do
    let(:mock_response) { double(success?: true) }

    before do
      allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: mock_response))
      allow(service).to receive(:new_channel_id).and_return('C12345')
    end

    it 'whitelists the channel successfully' do
      expect { service.send(:whitelist_channel) }.not_to raise_error
    end

    it 'raises an error if whitelisting fails' do
      allow(mock_response).to receive(:success?).and_return(false)
      expect { service.send(:whitelist_channel) }.to raise_error(StandardError, "Failed to Whitelist Channel")
    end
  end

  describe '#update_testing_group_details' do
    it 'updates testing group with the correct values' do
      allow(service).to receive(:new_channel_id).and_return('new_channel_id')
      service.send(:update_testing_group_details)
      expect(testing_group[:channel_id]).to eq('new_channel_id')
      expect(testing_group[:channel_name]).to eq('Test Channel')
      expect(testing_group[:realm_team_id]).to eq('12345')
    end
  end

  describe '#add_bot_to_parent' do
    before do
      testing_group[:realm_team_id] = '12345'
    end

    it 'calls AddBotToGroupParent with correct parameters' do
      expect(ServiceBot::Msteams::Collaboration::AddBotToGroupParent).to receive(:new).with(
        { parent_group_id: '12345', tool: "ms_teams" }
      ).and_return(double(call: true))

      service.send(:add_bot_to_parent)
    end
  end

  describe '#channel_created?' do
    it 'returns true when channel status is 201' do
      service.instance_variable_set(:@channel, double(status: 201))
      expect(service.send(:channel_created?)).to be true
    end

    it 'returns false when channel status is not 201' do
      service.instance_variable_set(:@channel, double(status: 400))
      expect(service.send(:channel_created?)).to be false
    end
  end

  describe '#realm_team_id' do
    it 'returns the team_id from params' do
      expect(service.send(:realm_team_id)).to eq('12345')
    end
  end
end
