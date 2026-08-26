# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Requests::ChannelMessage do

  def channel_message_params
    {
      "appUser": {
        "role": 1,
        "externalUserId": "7839866231327254005",
        "profile": {
          "profileUniqueId": "sample@freshservice.com",
          "name": "FNU LNU"
        }
      },
      "metadata": {
        "requestTag": "1f5f49ed-9320-43b8-9442-3a92e41f9293"
      },
      "requestId": "1f5f49ed-9320-43b8-9442-3a92e41f9293",
      "conversationId": 7839866231326583000,
      "client": {
        "accountId": "1",
        "accountDomain": "sample.freshttl.com",
        "channelUniqueId": "abe92291-f109-4e88-9d54-2259bb87bd6c",
        "name": "FNU LNU",
        "applicationId": "3",
        "channelId": "7839866231326595989",
        "orgId": "460350611790661229"
      },
      "channelType": "MS_TEAMS",
      "event": "MESSAGE_RECEIVED",
      "message": {
        "content": {
          "payLoad": {
            "replyToId": "1668490501679",
            "action": "fetch_approval",
            "approval_id": 2
          },
          "type": "INTERACTIVE"
        }
      },
      "receivedAt": 1668490512853,
      "subdomain": "channel-us",
      "version": "1.0.0"
    }
  end

  describe '#process_req' do
    before(:each) do
      @agent.make_current
      @account.main_portal_from_cache.make_current
    end

    context 'when the event is MESSAGE_RECEIVED and scope is DM' do
      it 'calls freddy advise api' do
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
        ServiceBot::Requests::ChannelMessage.new(channel_message_params).process_req
      end

      it 'verifies dm channel context' do
        channel_message = ServiceBot::Requests::ChannelMessage.new(channel_message_params)
        channel_context = channel_message.send('channel_context')
        expect(channel_context).to eq({ event_type: :message_received, scope: "DM", channel_type: "MS_TEAMS", channel_id: '7839866231326595989', user_email: "sample@freshservice.com" })
      end
    end
  end
end
