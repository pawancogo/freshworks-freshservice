# frozen_string_literal: true

module StatusPage
  module ErrorHandler
    extend ActiveSupport::Concern

    included do
      rescue_from RestClient::Exception, with: :render_request_errors
    end

    private

    def render_request_errors(exception)
      render_data({errors: handle_errors(exception)}, status: exception.http_code)
    end

    def handle_errors(exception)
      errmsg = JSON.parse(exception.http_body) || {}
      errmsg['errors'].presence || errmsg
    rescue JSON::ParserError
      exception.http_body
    end
  end
end
