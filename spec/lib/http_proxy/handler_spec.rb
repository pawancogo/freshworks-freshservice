# frozen_string_literal: true
require 'spec_helper'

describe HttpProxy::Handler do
  context 'when handler_type is NOT specified' do
    it 'raises not implemented error' do
      expect { described_class.new.call }
      .to raise_error(NotImplementedError, 'Missing Handler Type')
    end
  end

  context 'when described_class is initialized' do
    it 'returns default value' do
      handler = described_class.new
      expect(handler.request_method).to eq(:get)
      expect(handler.url).to eq(nil)
      expect(handler.body).to eq(nil)
      expect(handler.params).to eq({})
      expect(handler.headers).to eq(nil)
      expect(handler.adapter).to eq(:typhoeus)
    end

    context 'when handler_type timeouts are specified in http_proxy.yml' do
      it 'returns corresponding handler_type specific timeouts' do
        handler = described_class.new
        allow_any_instance_of(described_class).to receive(:handler_type).and_return(:custom_reports)
        expect(handler.instance_eval('read_timeout')).to eq(HttpProxy::Constants.get_config.dig(:custom_reports, :read_timeout))
      end
    end

    context 'when handler_type timeouts are NOT specified in http_proxy.yml' do
      it 'returns default timeouts from http_proxy.yml' do
        handler = described_class.new
        allow_any_instance_of(described_class).to receive(:handler_type).and_return(Faker::Lorem.word)
        expect(handler.instance_eval('read_timeout')).to eq(HttpProxy::Constants.get_config[:read_timeout])
        expect(handler.instance_eval('open_timeout')).to eq(HttpProxy::Constants.get_config[:open_timeout])
      end
    end
  end

  describe 'with valid request' do
    before(:each) do
      stub_request(:any, 'http://example.com').to_return(
          status: 200,
          body: JSON.generate('data': 'test'),
          headers: { 'Content-Type' => 'application/json' }
        )
      allow_any_instance_of(described_class).to receive(:url).and_return('http://example.com')
      allow_any_instance_of(described_class).to receive(:handler_type).and_return('test_handler')
    end

    it 'returns successfull response' do
      response = described_class.new.call
      expect(response.status).to eq(200)
      expect(response.body.dig('data')).to eq('test')
    end

    context 'when Circuitbox connection remains open' do
      it 'raises Circuitbox::OpenCircuitError' do
        allow_any_instance_of(described_class).to receive(:call).and_raise(Circuitbox::OpenCircuitError.new(:test_handler))
        expect { described_class.new.call }.to raise_error(Circuitbox::OpenCircuitError)
      end
    end

    context 'when external service request (via Faraday client) is not reachable' do
      it 'raises Circuitbox::ServiceFailureError' do
        stub_request(:any, 'http://example.com').to_raise(Faraday::TimeoutError)
        expect { described_class.new.call }.to raise_error(Circuitbox::ServiceFailureError)
      end
    end
  end
end
