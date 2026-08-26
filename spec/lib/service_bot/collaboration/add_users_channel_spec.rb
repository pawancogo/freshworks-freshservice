# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Collaboration::AddUsersChannel do
  setup :activate_authlogic

  let(:current_account) do
    double('Account', id: 1, agents_from_cache: [
      double('Agent', email: 'agent1@example.com', user_id: 1),
      double('Agent', email: 'agent2@example.com', user_id: 2)
    ])
  end

  before do
    allow(Account).to receive(:current).and_return(current_account)
  end

  PARAMS = { group_id: '789123987213212', tool: ServiceBot::Collaboration::Constants::SLACK_TOOL }

  describe '#call' do
    context 'when both agent_ids and agent_emails are blank' do
      it 'returns [:bad_request, 400]' do
        params = PARAMS.merge(agent_ids: nil, agent_emails: nil)
        result = ServiceBot::Collaboration::AddUsersChannel.new(params).call
        expect(result).to eq([:bad_request, 400])
      end
    end

    context 'when either agent_ids or agent_emails are present' do
      it 'calls http_call' do
        params = PARAMS.merge(agent_ids: [1], agent_emails: nil)
        add_users_channel = ServiceBot::Collaboration::AddUsersChannel.new(params)

        expect(add_users_channel).to receive(:http_call)
        add_users_channel.call
      end
    end
  end

  describe '#get_emails' do
    shared_examples 'returns correct emails' do |agent_ids, agent_emails, expected_result|
      it "returns #{expected_result}" do
        params = PARAMS.merge(agent_ids: agent_ids, agent_emails: agent_emails)
        result = ServiceBot::Collaboration::AddUsersChannel.new(params).send(:get_emails)
        expect(result).to match_array(expected_result)
      end
    end

    include_examples 'returns correct emails', [1, 2], nil, ['agent1@example.com', 'agent2@example.com']
    include_examples 'returns correct emails', nil, ['test@example.com'], ['test@example.com']
    include_examples 'returns correct emails', [1], ['test@example.com', 'agent1@example.com'], ['test@example.com', 'agent1@example.com']
    include_examples 'returns correct emails', nil, nil, []
  end


  describe '#body' do
    it 'returns the correct body with emails' do
      params = PARAMS.merge(agent_ids: [1], agent_emails: ['test@example.com'], realm_workspace_id: 'ABCD1234')
      add_users_channel = ServiceBot::Collaboration::AddUsersChannel.new(params)
      expect(add_users_channel.send(:body)).to eq({
        act_as: 'user',
        realm: ServiceBot::Collaboration::Constants::SLACK_TOOL,
        realm_workspace_id: 'ABCD1234',
        users: ['test@example.com', 'agent1@example.com']
      })
    end
  end

  describe '#jwt_payload' do
    it 'returns the correct JWT payload' do
      add_users_channel = ServiceBot::Collaboration::AddUsersChannel.new(PARAMS)
      allow(User).to receive_message_chain(:current, :email).and_return('current_user@example.com')
      expected_payload = {
        product: ServiceBot::Collaboration::Constants::FRESHSERVICE,
        product_account_id: current_account.id,
        exp: (ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i),
        is_server: true,
        user_email: 'current_user@example.com'
      }
      expect(add_users_channel.send(:jwt_payload)).to eq(expected_payload)
    end
  end

end
