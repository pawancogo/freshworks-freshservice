# frozen_string_literal: true

class CdsProxy < HttpBaseProxy
  def initialize(url:, request_method:, conv_scoper:, body: {}, params: nil)
    @request_method = request_method
    @body = body
    @url = url
    @conv_scoper = conv_scoper
    @params = params
  end

  def call
    log_request
    response = super
    log_response(response)
    response
  end

  def headers
    {
      'Content-Type' => 'application/json',
      'X-ClientToken' => "freshservice #{jwt_token}",
      'X-Conv-Scoper' => @conv_scoper,
      'X-Transaction-Id' => Thread.current[:message_uuid]
    }
  end

  private

  def jwt_token
    payload = { exp: (Time.now.to_i + ConversationStore::Constants::TOKEN_EXPIRY_TIME) }
    JWT.encode(payload, CONVERSATION_STORE_CONFIG[:secret], 'HS256')
  end

  def log_request
    Rails.logger.info "Request: uuid: #{Thread.current[:message_uuid]} timestamp: #{Time.now.utc} payload: #{@body.to_json}, url: #{@url}, method: #{@request_method}"
  end

  def log_response(response)
    Rails.logger.info "Response: uuid: #{Thread.current[:message_uuid]} timestamp: #{Time.now.utc} #{response.body}, status: #{response.status}"
  end
end
