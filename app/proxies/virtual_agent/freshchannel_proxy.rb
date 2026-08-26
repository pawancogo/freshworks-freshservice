# frozen_string_literal: true
class VirtualAgent::FreshchannelProxy < HttpBaseProxy
  def call
    log_request
    response = super
    log_response(response)
    response
  end

  def log_request
    Rails.logger.info "Request: payload: #{@body.to_json}, url: #{@url}, method: #{@request_method}"
  end

  def log_response(response)
    Rails.logger.info "Response: #{response.body} , status: #{response.status}"
  end
end
