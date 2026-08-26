# frozen_string_literal: true
require 'spec_helper'
Dir["#{Rails.root}/spec/app/proxies/shared_examples/*.rb"].each { |file| require file }

describe VirtualAgent::FreshchannelProxy, type: :serviceobject do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  # spec written for a http request via AnswerBot::NotificationsWorker
  let(:method) { :post }
  let(:service_bot_config) { SERVICE_BOT_CONFIG[:freshchannel].deep_symbolize_keys }
  let(:url) { "#{service_bot_config[:host]}#{service_bot_config[:notification_path]}" }
  let(:handler_type) { :slack_push_notification }
  let(:valid_headers) do {
      'Authorization' => service_bot_config[:authorization],
      'ACCOUNT_ID' => Account.current.id,
      'Content-Type' => 'application/json'
    }
  end
  let(:invalid_headers) { {'authorization' => 'Invalid'} }
  let(:valid_payload) { {} }

  let(:ok_response) { JSON.generate('result' => []) }
  let(:bad_request_response) { JSON.generate({ 'MESSAGE': 'may not be null', 'STATUS': 'FAILURE' }) }
  let(:forbidden_response) do
    JSON.generate({ 'MESSAGE': 'INVALID_AUTH_TOKEN',
               'STATUS': 'FAILURE' })
  end

  it_behaves_like 'ok_request'
  it_behaves_like 'bad_request'
  it_behaves_like 'forbidden_request'

  def make_proxy_call(headers: {}, body: {})
    described_class.new(
      headers: headers,
      body: body,
      request_method: :post,
      url: url,
      handler_type: handler_type
    ).call
  end
end
