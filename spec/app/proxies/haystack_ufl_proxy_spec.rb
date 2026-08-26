# frozen_string_literal: true
require 'spec_helper'
Dir[Rails.root.join('spec/app/proxies/shared_examples/*.rb')].each { |file| require file }

describe HaystackUflProxy, type: :serviceobject do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  let(:method) { :post }
  let(:url) { HAYSTACK_UFL_DEBUG_LOGS_CONFIG['endpoint'] }
  let(:valid_headers) { { 'Content-type' => 'application/json', 'X-Auth-Token' => HAYSTACK_UFL_DEBUG_LOGS_CONFIG['auth_token'] } }
  let(:valid_payload) { { "page": 1 } }
  let(:invalid_headers) { { 'Content-type' => 'application/json', 'X-Auth-Token' => 'random_text' } }

  let(:ok_response) { JSON.generate('result' => []) }
  let(:bad_request_response) { JSON.generate('errors': 'Bad Request') }
  let(:unauthorized_response) { JSON.generate('code': 'unauthorized', 'message': 'Unauthorized access') }
  it_behaves_like 'ok_request'
  it_behaves_like 'bad_request'
  it_behaves_like 'unauthorized_request'

  def make_proxy_call(headers: valid_headers, body: valid_payload, url: nil)
    described_class.new(
      body: body
    ).call
  end
end
