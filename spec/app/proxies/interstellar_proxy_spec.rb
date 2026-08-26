# frozen_string_literal: true
require 'spec_helper'
Dir[Rails.root.join('spec/app/proxies/shared_examples/*.rb')].each { |file| require file }

describe InterstellarProxy, type: :serviceobject do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  let(:method) { :post }
  let(:url) { INTERSTELLAR_CONFIG['contact_url'] }
  let(:valid_headers) { {'Authorization': INTERSTELLAR_CONFIG['access_key'], 'Content-Type': 'application/json'} }
  let(:valid_payload) { { 'email_id': Faker::Internet.email } }
  let(:invalid_headers) { { 'Content-type' => 'application/json', 'X-Auth-Token' => 'random_text' } }
  let(:handler_type) { :interstellar }

  let(:ok_response) { JSON.generate('result' => []) }
  let(:bad_request_response) { JSON.generate('errors': 'Bad Request') }
  let(:unauthorized_response) { JSON.generate('code': 'unauthorized', 'message': 'Unauthorized access') }
  it_behaves_like 'ok_request'
  it_behaves_like 'bad_request'
  it_behaves_like 'unauthorized_request'

  def make_proxy_call(headers: valid_headers, body: valid_payload)
    InterstellarProxy.new(
      request_method: :post,
      url: url,
      headers: headers,
      body: body,
      handler_type: handler_type).call
  end
end
