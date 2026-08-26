# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Gchat::TestingUserManager, type: :unit do
  let(:channel_id) { 'C12345' }
  let(:user_ids) { [1, 2, 3] }
  let(:user_emails) { %w[user1@example.com user2@example.com user3@example.com] }
  let(:service) { described_class.new(channel_id, user_ids) }
  let(:add_users_channel_instance) { instance_double(ServiceBot::Collaboration::AddUsersChannel) }

  before do
    allow(Account).to receive_message_chain(:current, :users, :where, :pluck).and_return(user_emails)
    allow(ServiceBot::Collaboration::AddUsersChannel).to receive(:new).and_return(add_users_channel_instance)
    allow(add_users_channel_instance).to receive(:call)
  end

  describe 'GCHAT constant' do
    it 'equals gchat' do
      expect(described_class::GCHAT).to eq('gchat')
    end
  end

  describe '#initialize' do
    it 'stores channel_id and user_ids' do
      expect(service.instance_variable_get(:@channel_id)).to eq(channel_id)
      expect(service.instance_variable_get(:@user_ids)).to eq(user_ids)
    end
  end

  describe '#call' do
    context 'when channel_id and user_ids are present' do
      it 'calls AddUsersChannel with correct parameters' do
        expect(ServiceBot::Collaboration::AddUsersChannel).to receive(:new).with({
          tool: "gchat",
          agent_emails: user_emails,
          group_id: channel_id
        }).and_return(add_users_channel_instance)

        expect(add_users_channel_instance).to receive(:call)

        service.call
      end
    end

    context 'when channel_id is nil' do
      let(:channel_id) { nil }
      it 'returns nil without calling AddUsersChannel' do
        expect(ServiceBot::Collaboration::AddUsersChannel).not_to receive(:new)
        expect(service.call).to be_nil
      end
    end

    context 'when channel_id is a blank string' do
      let(:channel_id) { '' }
      it 'returns nil without calling AddUsersChannel' do
        expect(ServiceBot::Collaboration::AddUsersChannel).not_to receive(:new)
        expect(service.call).to be_nil
      end
    end

    context 'when user_ids is nil' do
      let(:user_ids) { nil }
      it 'returns nil without calling AddUsersChannel' do
        expect(ServiceBot::Collaboration::AddUsersChannel).not_to receive(:new)
        expect(service.call).to be_nil
      end
    end

    context 'when user_ids are empty' do
      let(:user_ids) { [] }
      it 'returns nil without calling AddUsersChannel' do
        expect(ServiceBot::Collaboration::AddUsersChannel).not_to receive(:new)
        expect(service.call).to be_nil
      end
    end

    context 'when both channel_id and user_ids are nil' do
      let(:channel_id) { nil }
      let(:user_ids) { nil }
      it 'returns nil without calling AddUsersChannel' do
        expect(ServiceBot::Collaboration::AddUsersChannel).not_to receive(:new)
        expect(service.call).to be_nil
      end
    end
  end

  describe '#params (private)' do
    it 'returns hash with tool, agent_emails, and group_id' do
      expected_params = {
        tool: "gchat",
        agent_emails: user_emails,
        group_id: channel_id
      }
      expect(service.send(:params)).to eq(expected_params)
    end
  end

  describe '#user_emails (private)' do
    it 'fetches user emails from Account.current' do
      expect(service.send(:user_emails)).to eq(user_emails)
    end

    it 'is memoized' do
      first = service.send(:user_emails)
      second = service.send(:user_emails)
      expect(first).to equal(second)
    end
  end
end
