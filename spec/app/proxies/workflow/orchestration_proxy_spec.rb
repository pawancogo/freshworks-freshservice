# frozen_string_literal: true
require 'spec_helper'
Dir[Rails.root.join('spec/app/proxies/shared_examples/*.rb')].each { |file| require file }

describe Workflow::OrchestrationProxy, type: :serviceobject do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  let(:method) { :post }
  let(:url) { Itil::OrchestrationServerConstants::HAGRID_ORCH_URL % { app_name: 'app_name', 'action_name': 'action'} }
  let(:valid_payload) { { 'email_id': Faker::Internet.email } }
  let(:valid_headers)  { Itil::OrchestrationServerConstants::OSR_AUTH_KEY }
  let(:invalid_headers) { {'Authorization' => 'Invalid'} }
  let(:valid_payload) { {} }

  let(:request_id) { '12345' }

  let(:ok_response) { JSON.generate('result' => []) }
  let(:bad_request_response) { JSON.generate('errors': 'Bad Request') }
  let(:unauthorized_response) { JSON.generate('code': 'unauthorized', 'message': 'Unauthorized access') }
  it_behaves_like 'ok_request'
  it_behaves_like 'bad_request'
  # it_behaves_like 'unauthorized_request'

  def make_proxy_call(headers: {}, body: {})
    described_class.new(
      url: url,
      body: body,
      request_id: request_id).call
  end
end
