# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Rts::Sender do
  include ChatbotSettingsHelper

  describe '#call' do
    let(:message) do
      {
        "context": {
          "account_domain": "mock_domain",
          "user_id": "mock_id",
          "feature": "mock_feature",
          "channel_id": "mock_channel",
          "ti": "mock_ti"
        },
        "msg": "mock_msg"
      }
    end
    let(:rts_send_message_url) { "#{ConvUiConfig['rts_url']}/v1/message/send/DUMMYACCOUNTID/mock_channel?serviceId=freshservice&ti=mock_ti" }
    let(:headers) { "dummy_header" }
    let(:rts_proxy_params) do
      {
        request_method: :post,
        url: rts_send_message_url,
        headers: headers,
        body: message,
        handler_type: :rts
      }
    end

    context 'when calling call method' do
      it 'calls RtsProxy' do
        # allow(Rts::Sender).to receive(:new).with(context: message[:context], message: message).and_return(double('Sender', rts_send_message_url: rts_send_message_url, headers: headers, call:nil))
        create_chatbot_setting unless @account.chatbot_setting
        allow(User).to receive(:current).and_return(double('User', id: 123))
        allow_any_instance_of(RtsProxy).to receive(:call).at_least(:once)
        Rts::Sender.new(context: message[:context], message: message).call
      end
    end
  end
end
