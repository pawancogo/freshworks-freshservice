# frozen_string_literal: true
require 'spec_helper'
RSpec.describe IntegrationServices::Services::Freshchannel::EmailSync do
  def channels_request_v1(account_id, user_email)
    {
      "app_user": {
        "profile": {
          "profile_unique_id": user_email
        }
      },
      "client": {
        "account_id": account_id
      },
      "channel_type": 'MS_TEAMS',
      "event": 'MESSAGE_RECEIVED',
      "message": {
        "content": {
          "type": 'TEXT',
          "text": 'Hi'
        }
      },
      "version": '1.0.0'
    }
  end

  def channels_request_v2(account, user_email)
    {
      'channel_type': 'MS_TEAMS',
      'id': 'msteams',
      'app_users': [{
                      'profile': {
                        'profile_unique_id': user_email
                      }
                    }],
      'client': {
        'account_id': account.id,
        'account_domain': account.full_domain,
        'channel_id': 1234,
        'application_id': 1
      },
      'event': 'MESSAGE_RECEIVED',
      'message': {
        'content': {
          'type': "TEXT",
          'text': "Hello"
        }
      }
    }
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  describe '#call' do
    context 'when 1.0.0 message_received event is received ' do
      it 'calls freshchannels teams api successfully' do
        @agent.make_current
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        response = IntegrationServices::Services::Freshchannel::EmailSync.new(params: channels_request_v1(@account.id, @agent.email )).call
        expect(response.status).to be 200
      end
    end

    context 'when 2.0.0 message_received event is received ' do
      it 'calls freshchannels teams api successfully' do
        @agent.make_current
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        response = IntegrationServices::Services::Freshchannel::EmailSync.new(params: channels_request_v2(@account, @agent.email )).call
        expect(response.status).to be 200
      end
    end
  end
end
