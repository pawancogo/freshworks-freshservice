# frozen_string_literal: true

require 'spec_helper'

RSpec.describe VirtualAgent::A3Proxy, type: :serviceobject do
  let(:request_method) { :put }
  let(:url) { '/advice' }
  let(:headers) { { 'Content-Type' => 'application/json', 'Authorization' => 'Bearer token' } }
  let(:body) { { payload: 'data' } }
  let(:handler_type) { :a3 }
  let(:response) { double('response', body: '{"status":"ok"}', status: 200) }

  before do
    allow(Thread.current).to receive(:[]).with(:message_uuid).and_return('msg-uuid')
    allow_any_instance_of(HttpProxy::Handler).to receive(:call).and_return(response)
  end

  describe '#call' do
    it 'calls log_request before the HTTP request' do
      proxy = described_class.new(
        request_method: request_method,
        url: url,
        headers: headers,
        body: body,
        handler_type: handler_type
      )
      expect(proxy).to receive(:log_request).ordered
      expect(proxy).to receive(:log_response).with(response).ordered
      proxy.call
    end

    it 'returns the response from the HTTP call' do
      proxy = described_class.new(
        request_method: request_method,
        url: url,
        headers: headers,
        body: body,
        handler_type: handler_type
      )
      expect(proxy.call).to eq(response)
    end
  end

  describe '#log_request' do
    it 'logs request with uuid, timestamp, payload, url and method' do
      proxy = described_class.new(
        request_method: request_method,
        url: url,
        headers: headers,
        body: body,
        handler_type: handler_type
      )
      expect(Rails.logger).to receive(:info).with(/Request: uuid: msg-uuid timestamp:.*payload: .*url: #{Regexp.escape(url)}, method: #{request_method}/)
      proxy.send(:log_request)
    end
  end

  describe '#log_response' do
    it 'logs response with uuid, timestamp, body and status' do
      proxy = described_class.new(
        request_method: request_method,
        url: url,
        headers: headers,
        body: body,
        handler_type: handler_type
      )
      expect(Rails.logger).to receive(:info).with(/Response: uuid: msg-uuid timestamp:.*#{Regexp.escape(response.body)}.*status: #{response.status}/)
      proxy.send(:log_response, response)
    end
  end
end
