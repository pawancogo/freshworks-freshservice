# frozen_string_literal: true

class RtsAccount
  attr_reader :id, :key

  def initialize(options)
    @current_account = Account.current
    @rts_url = "#{options[:host]}/account/register/#{options[:app_id]}"
    @app_secret = options[:app_secret]
  end

  def register
    response = JSON.parse(http_call(headers, payload, :post, @rts_url))
    @key = response['key']
    @id = response['accId']
  end

  private

    def payload
      { 'name': @current_account.name }.to_json
    end

    def headers
      { 'Content-Type': 'application/json', 'token': token }
    end

    def token
      JWT.encode({ 'exp': Time.zone.now.to_i + 1.hour, 'name': @current_account.id },
                 @app_secret)
    end

    def http_call(headers, payload, method, url)
      client = ServiceHelpers::ServiceClient.new(headers, payload, method, url,
                                                 :rts)
      client.make_request
    end
end
