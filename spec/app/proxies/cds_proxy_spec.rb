# frozen_string_literal: true
require 'spec_helper'
Dir[Rails.root.join('spec/app/proxies/shared_examples/*.rb')].each { |file| require file }

describe CdsProxy, type: :service do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  let(:method) { :post }
  let(:url) { ConversationStore::Constants::ENDPOINTS[:create_conversation] % { account_id: Account.current.id } }
  let(:configs) { CONVERSATION_STORE_CONFIG }
  let(:jwt_token) { JWT.encode({ exp: 20.days.from_now.to_i }, configs[:secret], 'HS256') }
  let(:valid_headers) do
    {
      'X-ClientToken' => "freshservice #{jwt_token}",
      'Content-Type' => 'application/json',
      'X-Conv-Scoper' => ConversationStore::Constants::NOTE_TRANSLATION_SCOPE
    }
  end
  let(:invalid_headers) { { 'Content-Type' => 'application/json', 'X-ClientToken' => "freshservice #{jwt_token}" } }

  let(:valid_payload) { {} }

  let(:ok_response) { JSON.generate({}) }
  let(:bad_request_response) do  JSON.generate({
                'status': 'BAD_REQUEST',
                'errors': [{ 'message': 'context_id: must not be null', 'key': 'context_id' }]
            })
  end
  let(:unauthorized_response) do
    JSON.generate({
                'status': 401,
                'error': 'Unauthorized',
                'message': 'Not Authorized'
              })
  end

  it_behaves_like 'ok_request'
  it_behaves_like 'bad_request'
  it_behaves_like 'unauthorized_request'

  def make_proxy_call(headers: {}, body: {})
    described_class.new(
      body: body,
      request_method: :post,
      conv_scoper: ConversationStore::Constants::NOTE_TRANSLATION_SCOPE,
      url: url
    ).call
  end
end
