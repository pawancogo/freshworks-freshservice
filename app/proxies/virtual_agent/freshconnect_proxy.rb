# frozen_string_literal: true
class VirtualAgent::FreshconnectProxy < HttpBaseProxy
  def call
    log_request
    response = super
    log_response(response)
    response
  end

  def log_request
    Rails.logger.info "Request: uuid: #{Thread.current[:message_uuid]} timestamp: #{Time.now.utc} payload: #{@body.to_json}, url: #{@url}, method: #{@request_method}, params: #{@params}"
  end

  def log_response(response)
    Rails.logger.info "Response: uuid: #{Thread.current[:message_uuid]} timestamp: #{Time.now.utc} #{response.body}, status: #{response.status}, x-fcon-trace-id: #{response.headers['x-fcon-trace-id']}"
  end
end
