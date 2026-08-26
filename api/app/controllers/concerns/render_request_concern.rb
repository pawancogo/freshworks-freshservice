# frozen_string_literal: true
module RenderRequestConcern
  include ErrorConcern

  def render_request_error(code, status, params_hash = {})
    @error = RequestError.new(code, params_hash)
    log_error_response @error
    render '/request_error', status: status
  end
end
