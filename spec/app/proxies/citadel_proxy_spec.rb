# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('spec/app/proxies/shared_examples/bad_request.rb').to_s
require Rails.root.join('spec/app/proxies/shared_examples/ok_request.rb').to_s
require Rails.root.join('spec/app/proxies/shared_examples/unauthorized_request.rb').to_s

describe CitadelProxy, type: :serviceobject do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
    allow(Rails.logger).to receive(:info)
  end

  let(:method) { :post }
  let(:base_url) { 'https://citadel.example.com' }
  let(:url) { "#{base_url}/mappings" }
  let(:valid_headers) do
    {
      'Authorization' => 'Bearer test_token',
      'Content-Type' => 'application/json',
      'X-FWI-Client-ID' => 'freshservice'
    }
  end
  let(:invalid_headers) { { 'Content-Type' => 'application/json' } }
  let(:valid_payload) { { targetShell: 'default', tenantId: '123', tenantDomain: 'example.com' } }
  let(:query_params) { { tenantId: '123' } }
  let(:handler_type) { :citadel }

  let(:ok_response) { JSON.generate('result' => { id: 1 }) }
  let(:bad_request_response) { JSON.generate('errors': 'Bad Request') }
  let(:unauthorized_response) { JSON.generate('code': 'unauthorized', 'message': 'Unauthorized access') }

  it_behaves_like 'ok_request'
  it_behaves_like 'bad_request'
  it_behaves_like 'unauthorized_request'

  describe '#call' do
    context 'with valid request' do
      it 'logs the request information' do
        stub_request(method, url)
          .to_return(status: 200, body: ok_response)

        make_proxy_call(headers: valid_headers, body: valid_payload)

        expect(Rails.logger).to have_received(:info).with(
          match(/Citadel API Request: method: #{method}, url: #{url}, payload: #{Regexp.escape(valid_payload.to_json)}/)
        )
      end

      it 'logs the response information' do
        stub_request(method, url)
          .to_return(status: 200, body: ok_response)

        make_proxy_call(headers: valid_headers, body: valid_payload)

        expect(Rails.logger).to have_received(:info).with(
          match(/Citadel API Response: Status 200/)
        )
        expect(Rails.logger).to have_received(:info).with(
          match(/Citadel Response Body: #{Regexp.escape(ok_response)}/)
        )
      end

      it 'logs query params when present' do
        stub_request(:get, "#{base_url}/mappings")
          .with(query: query_params)
          .to_return(status: 200, body: ok_response)

        make_proxy_call(
          request_method: :get,
          headers: valid_headers,
          body: nil,
          params: query_params
        )

        expect(Rails.logger).to have_received(:info).with(
          include("params: #{query_params}")
        )
      end

      it 'returns the response from super' do
        stub_request(method, url)
          .to_return(status: 200, body: ok_response)

        response = make_proxy_call(headers: valid_headers, body: valid_payload)

        expect(response.status).to eq(200)
        expect(response.body).to include(ok_response)
      end
    end

    context 'with response without body' do
      it 'only logs response status' do
        stub_request(method, url)
          .to_return(status: 204, body: '')

        make_proxy_call(headers: valid_headers, body: valid_payload)

        expect(Rails.logger).to have_received(:info).with(
          match(/Citadel API Response: Status 204/)
        )
        expect(Rails.logger).not_to have_received(:info).with(
          match(/Citadel Response Body:/)
        )
      end
    end

    context 'with nil body in request' do
      it 'handles nil body gracefully in logging' do
        stub_request(:get, url)
          .to_return(status: 200, body: ok_response)

        make_proxy_call(
          request_method: :get,
          headers: valid_headers,
          body: nil
        )

        expect(Rails.logger).to have_received(:info).with(
          match(/payload: /)
        )
      end
    end
  end

  def make_proxy_call(headers: valid_headers, body: valid_payload, request_method: method, params: nil)
    described_class.new(
      request_method: request_method,
      url: url,
      headers: headers,
      body: body,
      params: params,
      handler_type: handler_type
    ).call
  end
end
