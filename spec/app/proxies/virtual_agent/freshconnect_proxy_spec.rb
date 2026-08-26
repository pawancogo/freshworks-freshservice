# frozen_string_literal: true
require 'spec_helper'
Dir["#{Rails.root}/spec/app/proxies/shared_examples/*.rb"].each { |file| require file }

describe VirtualAgent::FreshconnectProxy, type: :serviceobject do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  # spec written for a http request via IntegrationServices::Services::Freshconnect::AccountUpdater
  let(:method) { :patch }
  let(:url) { "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/v3/products/-/accounts/-" }
  let(:handler_type) { :freshconnect }
  let(:jwt_token) do JWT.encode({
      'product': 'freshservice',
      'product_account_domain': Account.current.full_domain,
      'exp': 1.hour.from_now.to_i
    }, SecureRandom.hex)
  end
  let(:valid_headers) do
    {
      'AUTHORIZATION' => jwt_token,
      'Content-Type' => 'application/json'
    }
  end
  let(:valid_payload) { {} }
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
      headers: headers,
      body: body,
      request_method: :patch,
      url: url,
      handler_type: handler_type
    ).call
  end
end
