# frozen_string_literal: true
require 'spec_helper'

describe HttpProxy::Client do
  let(:test_url) { 'http://www.example.com/' }
  let(:adapter) { :typhoeus }
  let(:conn) { described_class.send(:client, adapter) }
  let(:request_params) do
    {
      method: :get,
      url: test_url,
      headers: {},
      params: {},
      body: nil,
      adapter: adapter,
      open_timeout: 10,
      read_timeout: 10
    }
  end
  describe 'http client' do
    context 'when http connection is established' do
      it 'must be a FaradayConnection' do
        expect(conn).to be_an_instance_of(Faraday::Connection)
      end

      it 'must be a FaradayConnection when flat params encoder is true' do
        connection = described_class.send(:client, adapter, flat_params_encoder: true)
        expect(connection).to be_an_instance_of(Faraday::Connection)
      end
    end

    context 'when multipart is true' do
      it 'must be a FaradayConnection' do
        connection = described_class.send(:client, adapter, multipart: true)
        expect(connection).to be_an_instance_of(Faraday::Connection)
      end

      it 'must include multipart handler' do
        connection = described_class.send(:client, adapter, multipart: true)
        expect(connection.builder.handlers).to include('Faraday::Request::Multipart')
      end
    end

    context 'when adapter type is specified' do
      it 'must open connection via specified adapter' do
        expect(conn.builder.adapter.name).to eq('Faraday::Adapter::Typhoeus')
      end
    end

    context 'when adapter type is NOT specified' do
      it 'must throw argument error' do
        expect { described_class.send(:client) }.to raise_error(ArgumentError)
      end
    end
  end

  describe 'http request' do
    context 'when http request is made with valid params' do
      it 'must give successfull response' do
        stub_request(:get, test_url).to_return(status: 200, body: '', headers: {})
        response = described_class.request(**request_params)
        expect(response.status).to eq(200)
        expect(response.body).to eq('')
      end

      it 'must give successfull response with flat params encoder is true' do
        stub_request(:get, test_url).to_return(status: 200, body: '', headers: {})
        request_params[:flat_params_encoder] = true
        response = described_class.request(**request_params)
        expect(response.status).to eq(200)
        expect(response.body).to eq('')
      end
    end

    context 'when http request is made without params' do
      it 'must throw argument error' do
        expect { described_class.request }.to raise_error(ArgumentError)
      end
    end
  end
end
