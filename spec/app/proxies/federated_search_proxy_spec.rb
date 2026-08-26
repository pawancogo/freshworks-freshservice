# frozen_string_literal: true
require 'spec_helper'
Dir[Rails.root.join('spec/app/proxies/shared_examples/*.rb')].each { |file| require file }

describe FederatedSearchProxy do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  # spec written for a http request via FederatedSearch::Datasource::Create
  let(:method) { :post }
  let(:url) { "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{Account.current.id}/datasources" }
  let(:handler_type) { :search }
  let(:jwt_token) do JWT.encode({
      'product': 'freshservice',
      'product_account_domain': Account.current.full_domain,
      'exp': 1.hour.from_now.to_i
    }, SecureRandom.hex)
  end

  let(:valid_headers) do
    {
      'X-Auth-Token': ES_V2_CONFIG[:auth_token]
    }
  end

  let(:valid_payload) do
    {
      type: 'sharepoint',
      config: {
        domain: 'suryadavinci',
        tenant_id: '1234',
        client_id: SHAREPOINT_CONFIG[:client_id],
        client_secret: SHAREPOINT_CONFIG[:client_secret]
      }
    }
  end

  let(:invalid_headers) { { 'authorization' => 'Invalid'} }

  let(:ok_response) { JSON.generate('result' => []) }
  let(:bad_request_response) { JSON.generate({ 'message': 'may not be null' }) }
  let(:unauthorized_response) do
    JSON.generate({ 'error': 'Unauthorized',
                  'message': 'Full authentication is required to access this resource'})
  end

  it_behaves_like 'ok_request'
  it_behaves_like 'bad_request'
  it_behaves_like 'unauthorized_request'

  def make_proxy_call(headers: {}, body: {})
    described_class.new(
      request_method: :post,
      url: url,
      headers: headers,
      body: body,
      handler_type: handler_type).call
  end
end
