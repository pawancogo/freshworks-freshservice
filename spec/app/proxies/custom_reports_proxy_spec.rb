# frozen_string_literal: true
require 'spec_helper'
Dir["#{Rails.root}/spec/app/proxies/shared_examples/*.rb"].each { |file| require file }

describe CustomReportsProxy, type: :serviceobject do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  let(:method) { :post }
  let(:url) { ReportsAppConfig::ITIL_CUSTOM_REPORTS_URL }
  let(:valid_headers) { { 'Content-Type' => 'application/json' } }
  let(:valid_payload) { {} }

  let(:ok_response) { JSON.generate('result' => []) }
  let(:bad_request_response) { JSON.generate('errors' => 'Bad Request') }

  it_behaves_like 'ok_request'
  it_behaves_like 'bad_request'

  def make_proxy_call(headers: {}, body: {})
    described_class.new(
      payload: body,
      url: url
    ).call
  end
end
