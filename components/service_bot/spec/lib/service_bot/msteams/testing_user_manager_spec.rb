# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Msteams::TestingUserManager, type: :unit do
  let(:channel_id) { 'channel-1' }
  let(:user_ids) { [1, 2, 3] }
  let(:user_emails) { %w[user1@example.com user2@example.com user3@example.com] }
  let(:add_users_channel_instance) { instance_double(ServiceBot::Collaboration::AddUsersChannel) }
  let(:service) { described_class.new(channel_id, user_ids) }

  before do
    allow(Account).to receive_message_chain(:current, :users, :where, :pluck).and_return(user_emails)
    allow(ServiceBot::Collaboration::AddUsersChannel).to receive(:new).and_return(add_users_channel_instance)
    allow(add_users_channel_instance).to receive(:call)
  end

  describe '#call' do
    context 'when channel_id and user_ids are present' do
      it 'invokes AddUsersChannel with the ms_teams tool and resolved emails' do
        expect(ServiceBot::Collaboration::AddUsersChannel).to receive(:new).with(
          tool: 'ms_teams',
          group_id: channel_id,
          agent_emails: user_emails
        ).and_return(add_users_channel_instance)
        expect(add_users_channel_instance).to receive(:call)

        service.call
      end
    end

    context 'when channel_id is blank' do
      let(:channel_id) { nil }

      it 'does not call AddUsersChannel' do
        expect(ServiceBot::Collaboration::AddUsersChannel).not_to receive(:new)
        service.call
      end
    end

    context 'when user_ids are empty' do
      let(:user_ids) { [] }

      it 'does not call AddUsersChannel' do
        expect(ServiceBot::Collaboration::AddUsersChannel).not_to receive(:new)
        service.call
      end
    end

    context 'when user_ids contain nil entries' do
      let(:user_ids) { [nil, 1, nil] }

      it 'compacts nils before resolving emails' do
        service.call
        expect(service.instance_variable_get(:@user_ids)).to eq([1])
      end
    end
  end
end
