# frozen_string_literal: true

require_relative '../../spec_helper'

module Csat
  RSpec.describe Proxy do
    let(:request_method) { :post }
    let(:config_keys) { :tenants }
    let(:body) { { key: 'value' }.to_json }
    let(:params) { { param1: 'value1', param2: 'value2' } }
    let(:payload) { { user_id: 1, exp: Time.now.to_i + 3600 } }
    let(:proxy) { described_class.new(request_method: request_method, config_keys: config_keys, body: body, params: params, payload: payload) }

    describe '#initialize' do
      it 'initializes with the correct attributes' do
        expect(proxy.request_method).to eq(request_method)
        expect(proxy.body).to eq(body)
        expect(proxy.config_keys).to eq(config_keys)
        expect(proxy.params).to eq(params)
        expect(proxy.payload).to eq(payload)
      end
    end

    describe '#url' do
      it 'constructs the correct URL' do
        expect(proxy.url).to eq('https://surveyserv-internal-sandbox.freshworksapi.com/api/v1/tenants')
      end
    end

    describe '#headers' do
      it 'returns the correct headers' do
        allow(proxy).to receive(:generate_survey_token).and_return('SECRET_SERVICE')
        expect(proxy.headers).to eq({
          'Authorization' => 'Bearer SECRET_SERVICE',
          'Content-Type' => 'application/json'
        })
      end

      it 'returns the correct headers with multipart' do
        proxy_multipart = described_class.new(request_method: request_method, config_keys: config_keys, body: body, params: params, payload: payload, multipart: true)
        allow(proxy_multipart).to receive(:generate_survey_token).and_return('SECRET_SERVICE')
        expect(proxy_multipart.headers).to eq({
          'Authorization' => 'Bearer SECRET_SERVICE',
          'Content-Type' => 'multipart/form-data'
        })
      end
    end

    describe '#generate_survey_token' do
      it 'generates a valid JWT token' do
        token = proxy.generate_survey_token
        decoded_token = JWT.decode(token, SURVEY_SERV_CONFIG[:client_secret], 'HS512')
        expect(decoded_token[0]).to include('user_id' => 1)
      end
    end

    describe '#handler_type' do
      it 'returns the correct handler type' do
        expect(proxy.handler_type).to eq(:survey_serv)
      end
    end

    describe '#flat_params_encoder' do
      it 'returns the correct flat_params_encoder' do
        expect(proxy.flat_params_encoder).to(be_truthy)
      end
    end
  end
end
