# frozen_string_literal: true

module Ams
  module RenderConcern
    # for validating fields in itildesk which are stored in AMS
    def render_errors(errors, meta = {})
      @errors = ErrorHelper.format_error(errors, meta)
      log_error_response @errors
      render '/bad_request_error', status: meta[:code] || :unprocessable_entity
    end

    def render_response(data)
      @json_response = data
      render '/json_response'
    end
  end
end
