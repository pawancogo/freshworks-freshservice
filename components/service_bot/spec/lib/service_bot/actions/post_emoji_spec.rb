# frozen_string_literal: true
# spec/service_bot/actions/post_emoji_spec.rb
require 'rails_helper'

RSpec.describe ServiceBot::Actions::PostEmoji do
  let(:payload) { { body: 'emoji_body', thread_id: 'thread_id' } }
  let(:post_emoji) { described_class.new(payload: payload) }

  describe '#initialize' do
    it 'initializes with payload' do
      expect(post_emoji.instance_variable_get(:@payload)).to eq(payload)
      expect(post_emoji.instance_variable_get(:@account)).to eq(Account.current)
    end
  end

  describe '#call' do
    it 'calls http_call' do
      expect(post_emoji).to receive(:http_call)
      post_emoji.call
    end
  end

  describe '#http_call' do
    it 'makes an HTTP POST request with the correct parameters' do
      proxy_instance = instance_double(VirtualAgent::FreshconnectProxy)
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(proxy_instance)
      allow(proxy_instance).to receive(:call)

      post_emoji.send(:http_call)

      expect(VirtualAgent::FreshconnectProxy).to have_received(:new).with(
        request_method: :post,
        url: post_emoji.send(:url),
        headers: anything,
        body: payload[:body],
        handler_type: :freshconnect
      )
      expect(proxy_instance).to have_received(:call)
    end
  end

  describe '#url' do
    it 'returns the correct URL' do
      expected_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages/#{payload[:thread_id]}/emoji"
      expect(post_emoji.send(:url)).to eq(expected_url)
    end
  end

  describe '#jwt_payload' do
    it 'returns the correct JWT payload' do
      expected_payload = {
        product: 'freshservice',
        product_account_id: @account.id,
        exp: 1.hour.from_now.to_i,
        is_server: true
      }
      expect(post_emoji.send(:jwt_payload)).to eq(expected_payload)
    end
  end
end
