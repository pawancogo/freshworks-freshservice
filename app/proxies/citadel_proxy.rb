# frozen_string_literal: true

class CitadelProxy < HttpBaseProxy
  def call
    log_request
    response = super
    log_response(response)
    response
  end

  private

  def log_request
    Rails.logger.info("Citadel API Request: method: #{request_method}, url: #{url}, payload: #{body&.to_json}, params: #{params}")
  end

  def log_response(response)
    Rails.logger.info("Citadel API Response: Status #{response.status}")
    Rails.logger.info("Citadel Response Body: #{response.body}") if response.body.present?
  end
end
