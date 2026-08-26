# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Slack::TestingUserManager do
  let(:channel_id) { 'C12345' }
  let(:user_ids) { [1, 2, 3] }
  let(:workspace_id) { 'ABCD1234' }
  let(:user_emails) { %w[user1@example.com user2@example.com user3@example.com] }
  let(:service) { described_class.new(channel_id, user_ids, workspace_id) }
  let(:add_users_channel_instance) { instance_double(ServiceBot::Collaboration::AddUsersChannel) }

  before do
    allow(Account).to receive_message_chain(:current, :users, :where, :pluck).and_return(user_emails)
    allow(ServiceBot::Collaboration::AddUsersChannel).to receive(:new).and_return(add_users_channel_instance)
    allow(add_users_channel_instance).to receive(:call)
  end

  describe '#call' do
    context 'when channel_id and user_ids are present' do
      it 'calls AddUsersChannel with correct parameters' do
        expect(ServiceBot::Collaboration::AddUsersChannel).to receive(:new).with({
          tool: "slack",
          agent_emails: user_emails,
          group_id: channel_id,
          realm_workspace_id: workspace_id
        }).and_return(add_users_channel_instance)

        expect(add_users_channel_instance).to receive(:call)

        service.call
      end
    end

    context 'when channel_id is nil' do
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
  end

  describe '#params' do
    it 'returns the correct parameters' do
      expected_params = {
        tool: "slack",
        agent_emails: user_emails,
        group_id: channel_id,
        realm_workspace_id: workspace_id
      }
      expect(service.send(:params)).to eq(expected_params)
    end
  end

  describe '#user_emails' do
    it 'fetches user emails from Account.current' do
      expect(service.send(:user_emails)).to eq(user_emails)
    end
  end
end
