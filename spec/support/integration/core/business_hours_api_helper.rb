# frozen_string_literal: true

require_relative '../base_api_helper'

# Business Hours API Helper
#
# Provides helper methods for business hours (business calendar) private API
# operations used in request specs (type: :request). Wraps all CRUD and
# ancillary endpoints for the Freshservice private business hours API.
#
# API Base Path: /api/_/business_hours
#
# Endpoints covered (from freshservice-private.yaml):
#   POST   /api/_/business_hours                                     — Create Business Hour
#   GET    /api/_/business_hours                                     — List All Business Hours
#   GET    /api/_/business_hours/:id                                 — View Business Hour
#   PUT    /api/_/business_hours/:id                                 — Update Business Hour (full)
#   PATCH  /api/_/business_hours/:id                                 — Update Business Hour (partial)
#   DELETE /api/_/business_hours/:id                                 — Delete Business Hour
#   GET    /api/_/business_hours/all_calendars                       — List All Calendars (id + name)
#
# Workspace-scoped variants:
#   POST   /api/_/ws/:workspace_id/business_hours                    — Create in workspace
#   GET    /api/_/ws/:workspace_id/business_hours                    — List in workspace
#   GET    /api/_/ws/:workspace_id/business_hours/:id                — View in workspace
#   PUT    /api/_/ws/:workspace_id/business_hours/:id                — Update in workspace
#   PATCH  /api/_/ws/:workspace_id/business_hours/:id                — Patch in workspace
#   DELETE /api/_/ws/:workspace_id/business_hours/:id                — Delete in workspace
#   GET    /api/_/ws/:workspace_id/business_hours/all_calendars      — All calendars in workspace
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Business Hours API', type: :request do
#     include Integration::Core::BusinessHoursApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists business hours' do
#       response_data = list_business_hours(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data['business_hours']).to be_an(Array)
#     end
#   end

module Integration
  module Core
    module BusinessHoursApiHelper
      include Integration::BaseApiHelper

      BUSINESS_HOURS_PATH = '/api/_/business_hours'

      # ──────────────────────────────────────────────
      # CREATE
      # ──────────────────────────────────────────────

      # Create a new business hour via the private API.
      #
      # Required params: name, time_zone, business_time_data
      #
      # @param name [String] Name of the business calendar (required)
      # @param time_zone [String] Time zone for the calendar (required, e.g. 'Chennai', 'UTC')
      # @param business_time_data [Hash] Working hours configuration (required)
      #   :working_hours [Hash] Day-indexed hash (keys "1"-"5" for Mon-Fri, "0"/"6" for Sun/Sat)
      #     Each day: { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' }
      #   :weekdays [Array<Integer>] Days considered weekdays (e.g. [1,2,3,4,5])
      #   :fullweek [Boolean] Whether the full week is a work week
      # @param description [String, nil] Description of the business calendar
      # @param holiday_data [Array<Array<String>>, nil] Holiday entries, each as [date, name]
      #   e.g. [['Jan 26', 'Republic Day'], ['Aug 15', 'Independence Day']]
      # @param workspace_id [Integer, nil] Workspace display ID (uses workspace-scoped path when set)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters to merge into the request body
      # @return [Hash, nil] Parsed JSON response body
      def create_business_hour(name:, time_zone:, business_time_data:, description: nil,
                               holiday_data: nil, workspace_id: nil, headers: {}, **extra_params)
        params = compact_params(
          name: name,
          time_zone: time_zone,
          business_time_data: business_time_data,
          description: description,
          holiday_data: holiday_data
        ).merge(extra_params)

        path = business_hours_path(workspace_id: workspace_id)
        post path, params: params.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # LIST
      # ──────────────────────────────────────────────

      # List all business hours with optional pagination.
      #
      # @param page [Integer, nil] Page number for pagination
      # @param per_page [Integer, nil] Number of results per page
      # @param workspace_id [Integer, nil] Workspace display ID (uses workspace-scoped path when set)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_business_hours(page: nil, per_page: nil, workspace_id: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        path = business_hours_path(workspace_id: workspace_id)

        get path, params: query_params, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # VIEW
      # ──────────────────────────────────────────────

      # Retrieve a single business hour by ID.
      #
      # @param id [Integer] ID of the business hour to retrieve
      # @param workspace_id [Integer, nil] Workspace display ID (uses workspace-scoped path when set)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_business_hour(id:, workspace_id: nil, headers: {})
        path = business_hours_path(workspace_id: workspace_id)

        get "#{path}/#{id}", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE (full replacement)
      # ──────────────────────────────────────────────

      # Update an existing business hour via PUT (full replacement).
      #
      # @param id [Integer] ID of the business hour to update
      # @param workspace_id [Integer, nil] Workspace display ID (uses workspace-scoped path when set)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Business hour attributes to set (name, time_zone, business_time_data, etc.)
      # @return [Hash, nil] Parsed JSON response body
      def update_business_hour(id:, workspace_id: nil, headers: {}, **attrs)
        path = business_hours_path(workspace_id: workspace_id)

        put "#{path}/#{id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE (partial / patch)
      # ──────────────────────────────────────────────

      # Partially update an existing business hour via PATCH.
      #
      # @param id [Integer] ID of the business hour to update
      # @param workspace_id [Integer, nil] Workspace display ID (uses workspace-scoped path when set)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Business hour attributes to update
      # @return [Hash, nil] Parsed JSON response body
      def patch_business_hour(id:, workspace_id: nil, headers: {}, **attrs)
        path = business_hours_path(workspace_id: workspace_id)

        patch "#{path}/#{id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DELETE
      # ──────────────────────────────────────────────

      # Delete a business hour by ID.
      #
      # @param id [Integer] ID of the business hour to delete
      # @param workspace_id [Integer, nil] Workspace display ID (uses workspace-scoped path when set)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response body is empty on successful deletion (204)
      def delete_business_hour(id:, workspace_id: nil, headers: {})
        path = business_hours_path(workspace_id: workspace_id)

        delete "#{path}/#{id}", headers: headers
        nil
      end

      # ──────────────────────────────────────────────
      # ALL CALENDARS
      # ──────────────────────────────────────────────

      # List all business hour calendars (id and name only).
      # Returns a lightweight list suitable for dropdowns.
      #
      # @param workspace_id [Integer, nil] Workspace display ID (uses workspace-scoped path when set)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body { "business_hours" => [{ "id" => N, "name" => "..." }] }
      def list_all_business_hour_calendars(workspace_id: nil, headers: {})
        path = business_hours_path(workspace_id: workspace_id)

        get "#{path}/all_calendars", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CONVENIENCE / FACTORY METHODS
      # ──────────────────────────────────────────────

      # Build default business hour attributes suitable for creation.
      # Generates a standard Mon-Fri 9am-5pm calendar.
      # Override any key by passing keyword arguments.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] Business hour attributes hash
      def default_business_hour_attrs(**overrides)
        weekday_hours = (1..5).each_with_object({}) do |day, h|
          h[day.to_s] = { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' }
        end

        {
          name: "Business Hours #{SecureRandom.hex(4)}",
          description: 'Auto-generated business hour for integration testing',
          time_zone: 'UTC',
          business_time_data: {
            working_hours: weekday_hours,
            weekdays: [1, 2, 3, 4, 5],
            fullweek: false
          }
        }.merge(overrides)
      end

      # Create a business hour and return its parsed data, raising on failure.
      # Useful for setting up test prerequisites (e.g. when a group needs a business_hours_id).
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param workspace_id [Integer, nil] Workspace display ID
      # @param attrs [Hash] Business hour attributes (defaults are provided)
      # @return [Hash] The created business hour hash from the response
      # @raise [RuntimeError] If the creation request does not return 200/201
      def create_business_hour!(headers:, workspace_id: nil, **attrs)
        merged = default_business_hour_attrs(**attrs)
        create_business_hour(
          name: merged.delete(:name),
          time_zone: merged.delete(:time_zone),
          business_time_data: merged.delete(:business_time_data),
          workspace_id: workspace_id,
          headers: headers,
          **merged
        )
        parse_response_body!(expected_statuses: [200, 201], resource_name: 'business hour')&.dig('business_hours')
      end

      private

      # Build the base path, optionally scoped to a workspace.
      #
      # @param workspace_id [Integer, nil] Workspace display ID
      # @return [String] API path
      def business_hours_path(workspace_id: nil)
        return "#{BUSINESS_HOURS_PATH.sub('/business_hours', '')}/ws/#{workspace_id}/business_hours" if workspace_id

        BUSINESS_HOURS_PATH
      end
    end
  end
end
