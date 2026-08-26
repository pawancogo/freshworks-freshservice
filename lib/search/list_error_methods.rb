# frozen_string_literal: true
module Search
  module ListErrorMethods
    SEARCH_PAGE_LIMIT_MSG = "'page' and 'per_page' be lesser than or equal to 10000"
    PAGE_LIMIT_EXCEEDED = 'page_limit_exceeded'
    SEARCH_SERVICE_DOWN = 'search_service_down'

    private

    def render_search_error(error_msg = @error_msg)
      error_details = determine_error_details(error_msg)
      @response_data = format_error_response(error_details[:code], error_msg)
      render '/response', status: error_details[:status]
    end

    def determine_error_details(error_msg)
      return { code: PAGE_LIMIT_EXCEEDED, status: :bad_request } if error_msg&.include?(SEARCH_PAGE_LIMIT_MSG)
      { code: SEARCH_SERVICE_DOWN, status: :found }
    end

    def format_error_response(error_code, error_msg)
      {
        description: 'service down',
        errors: [
          { field: 'search_service', code: error_code, message: error_msg }
        ]
      }
    end
  end
end
