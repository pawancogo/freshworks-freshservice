# frozen_string_literal: true

class InterstellarProxy < HttpBaseProxy

  def call
    log_request
    response = super
    log_response(response)
    response
  end

  private

  def log_request
    Rails.logger.info "Request: payload: #{@body.to_json}, url: #{url}, method: #{request_method}, params: #{params}"
  end

  def log_response(response)
    Rails.logger.info "Response: #{response.body} , status: #{response.status}" unless response.status == 200 # logging non 200 response.
  end
end
