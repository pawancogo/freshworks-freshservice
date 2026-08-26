# frozen_string_literal: true
module Solution::KnowledgeCue::ResponseHelper

  def handle_freddy_errors
    begin
      yield
    rescue => e
      if e.is_a? RestClient::ExceptionWithResponse
        status_code = e.http_code
        error_message = "Rest Client exception -> #{e.message} #{e.response.body}"
      elsif e.is_a?(Circuitbox::OpenCircuitError) || e.is_a?(Circuitbox::ServiceFailureError)
        status_code = 503
        error_message = "Circuit Box service failure error -> #{e.message}"
      else
        status_code = 500
        error_message = "Unknown exception -> #{e.message}"
      end
      Rails.logger.error(error_message)
      NewRelic::Agent.notice_error(e)
      render_request_error(:unknown_error, status_code)
    end
  end
end
