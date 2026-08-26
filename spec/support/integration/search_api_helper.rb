# frozen_string_literal: true

require_relative 'base_api_helper'

# Search API Helper
#
# Provides helper methods for the cross-cutting search / autocomplete
# API operations used in request specs (type: :request). These
# endpoints live under the private API namespace and serve typeahead
# or quick-search needs across multiple resource types.
#
# Private API Base Path: /api/_/search
#
# Endpoint categories covered:
#
#   ── Private API (_) ──
#   Autocomplete — Departments  - search departments by name
#   Autocomplete — Locations    - search locations by name
#   Autocomplete — Requesters   - search requesters by name/email
#   Autocomplete — PM Requesters - search PM requesters (workload)
#   Solutions                    - search solution articles by term
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Search API', type: :request do
#     include Integration::SearchApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'autocompletes departments' do
#       autocomplete_departments(search: 'HR', headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module SearchApiHelper
    include Integration::BaseApiHelper

    SEARCH_PATH = '/api/_/search'

    # ════════════════════════════════════════════════════════════════
    #  AUTOCOMPLETE — DEPARTMENTS
    # ════════════════════════════════════════════════════════════════

    # Search departments via autocomplete.
    #
    # @param search [String] Search query string
    # @param workspace_id [Integer, nil] Filter by workspace ID
    # @param query_field [String, nil] Query field to search
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body with results array
    def autocomplete_departments(search:, workspace_id: nil, query_field: nil, headers: {})
      query_params = compact_params(search: search, workspace_id: workspace_id, qf: query_field)
      get "#{SEARCH_PATH}/autocomplete/departments", params: query_params, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  AUTOCOMPLETE — LOCATIONS
    # ════════════════════════════════════════════════════════════════

    # Search locations via autocomplete.
    #
    # @param search [String] Search query string
    # @param workspace_id [Integer, nil] Filter by workspace ID
    # @param query_field [String, nil] Query field to search
    # @param include_workspace [Boolean, nil] Include workspace in the response
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body with results array
    def autocomplete_locations(search:, workspace_id: nil, query_field: nil,
                               include_workspace: nil, headers: {})
      query_params = compact_params(
        search: search, workspace_id: workspace_id, qf: query_field,
        include_workspace: include_workspace
      )
      get "#{SEARCH_PATH}/autocomplete/locations", params: query_params, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  AUTOCOMPLETE — REQUESTERS
    # ════════════════════════════════════════════════════════════════

    # Search requesters via autocomplete.
    #
    # @param search [String] Search query string
    # @param workspace_id [Integer, nil] Filter by workspace ID
    # @param query_field [String, nil] Query field to search
    # @param include_workspaces [Boolean, nil] Include workspaces in the response
    # @param belongs_to_workspace_id [Integer, nil] Filter by workspace membership
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body with results array
    def autocomplete_requesters(search:, workspace_id: nil, query_field: nil,
                                include_workspaces: nil, belongs_to_workspace_id: nil,
                                headers: {})
      query_params = compact_params(
        search: search, workspace_id: workspace_id, qf: query_field,
        include_workspaces: include_workspaces,
        belongs_to_workspace_id: belongs_to_workspace_id
      )
      get "#{SEARCH_PATH}/autocomplete/requesters", params: query_params, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  AUTOCOMPLETE — PM REQUESTERS (WORKLOAD)
    # ════════════════════════════════════════════════════════════════

    # Search PM (project management) requesters via autocomplete.
    #
    # @param search [String] Search query string
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body with requesters array
    def autocomplete_pm_requesters(search:, headers: {})
      get "#{SEARCH_PATH}/autocomplete/pm-requesters",
          params: { search: search }, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  SEARCH — SOLUTIONS
    # ════════════════════════════════════════════════════════════════

    # Search solution articles by term.
    #
    # @param term [String] Search term
    # @param page [Integer, nil] Page number for pagination
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def search_solutions(term:, page: nil, headers: {})
      query_params = compact_params(term: term, page: page)
      get "#{SEARCH_PATH}/solutions", params: query_params, headers: headers
      parse_response_body
    end
  end
end
