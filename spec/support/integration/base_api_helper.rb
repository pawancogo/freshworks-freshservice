# frozen_string_literal: true

# Base API Helper
#
# Shared utility methods for integration API helpers.
# Include this module in resource-specific API helpers (e.g., AgentApiHelper,
# DepartmentApiHelper) to avoid duplicating common response-handling logic.
#
# This module expects the including context to have a `response` object
# available (as provided by Rails request specs).

module Integration
  module BaseApiHelper
    # Build standard JSON API headers with Basic auth.
    #
    # @param user [User] User whose single_access_token is used for auth
    # @param host [String, nil] Optional HTTP_HOST header value (for sharded accounts)
    # @return [Hash] Headers hash with Content-Type, Accept, and Authorization
    def json_api_headers(user, host: nil)
      hdrs = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => basic_auth_header(user)
      }
      hdrs['HTTP_HOST'] = host if host
      hdrs
    end

    # Generate a Basic Auth header value for a user.
    #
    # @param user [User] User whose single_access_token is used
    # @return [String] "Basic <base64(token:X)>"
    def basic_auth_header(user)
      "Basic #{Base64.strict_encode64("#{user.single_access_token}:X")}"
    end

    # Generate an invalid Basic Auth header for negative tests.
    #
    # @return [String] "Basic <base64(invalid_token:X)>"
    def invalid_auth_header
      "Basic #{Base64.strict_encode64('invalid_token:X')}"
    end

    # Parse the response body as JSON.
    # Returns nil if the body is blank (e.g., for 204 No Content).
    #
    # @return [Hash, Array, nil] Parsed JSON or nil
    def parse_response_body
      return nil if response.body.blank?

      JSON.parse(response.body)
    end

    # Assert that the response status matches the expected status and return parsed body.
    # Raises a RuntimeError with diagnostic information on mismatch.
    #
    # @param expected_statuses [Array<Integer>] Acceptable HTTP status codes
    # @param resource_name [String] Name of the resource for error messages
    # @return [Hash, Array, nil] Parsed JSON response body
    # @raise [RuntimeError] If the response status is not in expected_statuses
    def parse_response_body!(expected_statuses:, resource_name: 'resource')
      raise "Failed to process #{resource_name}: HTTP #{response.status} - #{response.body}" unless expected_statuses.include?(response.status)

      parse_response_body
    end

    # Build a query params hash, omitting nil values.
    #
    # @param params [Hash] Raw parameter hash (may contain nil values)
    # @return [Hash] Compacted hash with nil values removed
    def compact_params(**params)
      params.compact
    end
  end
end
