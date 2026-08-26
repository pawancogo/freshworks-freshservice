# frozen_string_literal: true
require 'spec_helper'
Dir["#{Rails.root}/spec/app/proxies/shared_examples/*.rb"].each { |file| require file }

describe VirtualAgent::FreddyProxy, type: :serviceobject do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  # spec written for a http request via IntegrationServices::Services::Freddy::Advice case
  let(:method) { :post }
  let(:configs) { MlServiceConfig[:freddy_advice] }
  let(:url) { "#{configs[:base_path]}#{configs[:advice_path]}" }
  let(:handler_type) { :freddy }
  let(:jwt_token) { JWT.encode({iss: AppConfig[:app_name].downcase, exp: 20.days.from_now.to_i }, configs[:secret], 'HS256') }
  let(:valid_headers) do
    {
      'authorization' => "Bearer #{jwt_token}",
      'Content-Type' => 'application/json',
      'X-Request-Id' => SecureRandom.uuid
    }
  end
  let(:invalid_headers) { {'authorization' => 'Invalid'} }

  let(:valid_payload) { {} }

  let(:ok_response) { JSON.generate({ 'status': 'ok', 'message': 'advice request accepted' }) }
  let(:bad_request_response) do  JSON.generate({
                'status': 'BAD_REQUEST',
                'errors': [{ 'message': 'accountId: must not be null', 'key': 'unknown' }]
            })
  end
  let(:unauthorized_response) do
    JSON.generate({
                'status': 401,
                'error': 'Unauthorized',
                'message': 'JWT token is missing',
                'path': '/api/v2/advice/ask'
              })
  end

  it_behaves_like 'ok_request'
  it_behaves_like 'bad_request'
  it_behaves_like 'unauthorized_request'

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
