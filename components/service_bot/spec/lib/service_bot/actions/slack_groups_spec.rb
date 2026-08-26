# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::SlackGroups do
  def slack_groups_body
    {
      data:{
        items: [{
          "id": "7839866231326663257",
          "realm_channel_id": "C02EZEH4EP9",
          "realm_channel_name": "general",
          "type": "PUBLIC",
          "is_archived": false
        }, {
          "id": "7839866231326663258",
          "realm_channel_id": "C04KVED2MQF",
          "realm_channel_name": "summa-name",
          "type": "PRIVATE",
          "is_archived": false
        }]
      }
    }.with_indifferent_access
  end
  describe '#call' do
    context 'when http call is successful' do
      it 'calls VirtualAgent::FreshconnectProxy with required params' do
        @agent.make_current
        url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups"
        slack_groups_response = double('SlackGroupsResponse', body: slack_groups_body)
        allow(slack_groups_response).to receive(:success?).and_return(true)
        allow(ServiceBot::Actions::ChannelUser).to receive(:new).and_return(1)
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            request_method: :get,
            url: url,
            handler_type: :freshconnect
          )
        ).and_return(double('SlackGroupsApi', call: slack_groups_response))
        expect(ServiceBot::Actions::SlackGroups.new.call).to eq(slack_groups_body.dig(:data, :items))
      end
    end

    context 'when http call fails' do
      it 'calls VirtualAgent::FreshconnectProxy with required params' do
        @agent.make_current
        url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups"
        slack_groups_response = double('SlackGroupsResponse', body: {})
        allow(slack_groups_response).to receive(:success?).and_return(false)
        allow(ServiceBot::Actions::ChannelUser).to receive(:new).and_return(0)
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            request_method: :get,
            url: url,
            handler_type: :freshconnect
          )
        ).and_return(double('SlackGroupsApi', call: slack_groups_response))
        expect(ServiceBot::Actions::SlackGroups.new.call).to eq([])
      end
    end
  end

  describe '#channel_name_for' do
    before do
      allow(ServiceBot::Actions::ChannelUser).to receive(:new).and_return(0)
    end

    it 'returns realm_channel_name for matching group id' do
      @agent.make_current
      slack_groups_response = double('SlackGroupsResponse', body: slack_groups_body)
      allow(slack_groups_response).to receive(:success?).and_return(true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double('SlackGroupsApi', call: slack_groups_response))

      result = described_class.new.channel_name_for('7839866231326663257')

      expect(result).to eq('general')
    end

    it 'returns empty string when group_id is blank' do
      @agent.make_current
      expect(VirtualAgent::FreshconnectProxy).not_to receive(:new)

      expect(described_class.new.channel_name_for(nil)).to eq('')
    end
  end

  describe 'slack-specific #realm and #act_as' do
    it 'returns slack for realm' do
      @agent.make_current
      expect(described_class.new.send(:realm)).to eq('slack')
    end

    context 'when check_slack_user_oauth_status returns 1' do
      it 'sets act_as to user in built params' do
        @agent.make_current
        allow(ServiceBot::Actions::ChannelUser).to receive(:new).with(params: { user_email: User.current.email })
          .and_return(double(call: { 'data' => { 'item' => { 'realms' => { 'slack' => { 'status' => '1' } } } } }))
        service = described_class.new
        expect(service.instance_variable_get(:@params)[:act_as]).to eq('user')
      end
    end

    context 'when check_slack_user_oauth_status returns 0' do
      it 'sets act_as to bot in built params' do
        @agent.make_current
        allow(ServiceBot::Actions::ChannelUser).to receive(:new).with(params: { user_email: User.current.email })
          .and_return(double(call: { 'data' => { 'item' => { 'realms' => { 'slack' => { 'status' => '0' } } } } }))
        service = described_class.new
        expect(service.instance_variable_get(:@params)[:act_as]).to eq('bot')
      end
    end
  end

  describe '#check_slack_user_oauth_status' do
  let(:user_email) { 'test.user@example.com' }
  let(:response_hash) { { 'data' => { 'item' => { 'realms' => { 'slack' => { 'status' => '1' } } } } } }
  let(:response_non_hash) { '' }

  before do
    allow(User).to receive_message_chain(:current, :email).and_return(user_email)
  end

  context 'when response is a valid Hash and contains Slack status' do
    it 'returns the Slack status as an integer' do
      allow(ServiceBot::Actions::ChannelUser).to receive(:new).with(params: { user_email: user_email })
        .and_return(double(call: response_hash))
      expect(ServiceBot::Actions::SlackGroups.new.send(:check_slack_user_oauth_status)).to eq(1)
    end
  end

  context 'when response is not a Hash' do
    it 'returns 0' do
      allow(ServiceBot::Actions::ChannelUser).to receive(:new).with(params: { user_email: user_email })
        .and_return(double(call: response_non_hash))
      expect(ServiceBot::Actions::SlackGroups.new.send(:check_slack_user_oauth_status)).to eq(0)
    end
  end

  context 'when an exception occurs during the call' do
    it 'logs an error and returns 0' do
      error_message = 'Some error'

      allow(ServiceBot::Actions::ChannelUser).to receive(:new).with(params: { user_email: user_email })
        .and_raise(StandardError.new(error_message))

      expect(ServiceBot::Actions::SlackGroups.new.send(:check_slack_user_oauth_status)).to eq(0)
    end
  end
end

  describe '#initialize' do
      let(:current_account) { instance_double('Account', id: 123) }

      before do
        allow(Account).to receive(:current).and_return(current_account)
        allow(User).to receive_message_chain(:current, :email).and_return('test.user@example.com')
        allow(ServiceBot::Actions::ChannelUser).to receive(:new).with(params: { user_email: 'test.user@example.com' })
          .and_return(double(call: { 'data' => { 'item' => { 'realms' => { 'slack' => { 'status' => '0' } } } } }))
      end

      context 'when params are not provided' do
        it 'sets default values for types, realm, act_as, and limit' do
          service = ServiceBot::Actions::SlackGroups.new
          expect(service.instance_variable_get(:@account)).to eq(current_account)
          expect(service.instance_variable_get(:@params)[:types]).to eq('PRIVATE,PUBLIC')
          expect(service.instance_variable_get(:@params)[:realm]).to eq('slack')
          expect(service.instance_variable_get(:@params)[:act_as]).to eq('bot')
          expect(service.instance_variable_get(:@params)[:limit]).to eq(200)
        end
      end

      context 'when custom params are provided' do
        it 'overrides default params with provided params' do
          custom_params = { types: 'PUBLIC', limit: 100 , workspace_id: 'ABCD1234'}
          service = ServiceBot::Actions::SlackGroups.new(params: custom_params)

          expect(service.instance_variable_get(:@account)).to eq(current_account)
          expect(service.instance_variable_get(:@params)[:types]).to eq('PUBLIC')
          expect(service.instance_variable_get(:@params)[:realm]).to eq('slack')
          expect(service.instance_variable_get(:@params)[:act_as]).to eq('bot')
          expect(service.instance_variable_get(:@params)[:limit]).to eq(100)
        end
      end

    end

end
