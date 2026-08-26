# frozen_string_literal: true

require_relative '../base_api_helper'

# Department API Helper
#
# Provides helper methods for department API operations (v2 + private)
# used in request specs (type: :request). Wraps all CRUD and
# ancillary endpoints for the Freshservice department API.
#
# v2 API Base Path:      /api/v2/departments
# Private API Base Path: /api/_/departments
#
# Endpoints covered:
#   POST   /api/v2/departments                   - Create Department (v2)
#   GET    /api/v2/departments                   - List Departments (v2)
#   GET    /api/v2/departments/:id               - View Department (v2)
#   PUT    /api/v2/departments/:id               - Update Department (v2)
#   DELETE /api/v2/departments/:id               - Delete Department (v2)
#   POST   /api/_/departments                    - Create Department
#   GET    /api/_/departments                    - List All Departments
#   GET    /api/_/departments/:id                - View Department
#   PUT    /api/_/departments/:id                - Update Department (full)
#   PATCH  /api/_/departments/:id                - Update Department (partial)
#   DELETE /api/_/departments/:id                - Delete Department
#   GET    /api/_/departments/:id/head-user      - Fetch Department Head
#   GET    /api/_/departments/configure_export   - Get Export Configuration
#   POST   /api/_/departments/export             - Export Departments
#   GET    /api/_/department_fields               - List Department Fields
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Department API', type: :request do
#     include Integration::UserManagement::DepartmentApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists departments' do
#       response_data = list_departments(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data['departments']).to be_an(Array)
#     end
#   end

module Integration
  module UserManagement
    module DepartmentApiHelper
      include Integration::BaseApiHelper

      DEPARTMENTS_V2_PATH   = '/api/v2/departments'
      DEPARTMENTS_PATH      = '/api/_/departments'
      DEPARTMENT_FIELDS_PATH = '/api/_/department_fields'

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2)
      #  Automation specs use Api::V2::Departments, so these helpers
      #  mirror that interface with Basic Auth headers.
      # ════════════════════════════════════════════════════════════════

      # Create a department via the public API (v2).
      #
      # @param params [Hash] Department attributes (flexible — no required kwargs)
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def create_department_v2(headers: {}, **params)
        post DEPARTMENTS_V2_PATH, params: params.to_json,
                                  headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Retrieve a single department by ID via the public API (v2).
      #
      # @param id [Integer] Department ID
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def get_department_v2(id:, headers: {})
        get "#{DEPARTMENTS_V2_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # List departments via the public API (v2) with optional filters.
      #
      # @param filters [Hash] Query params (per_page, page, query, etc.)
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def list_departments_v2(headers: {}, **filters)
        query_params = compact_params(**filters)
        get DEPARTMENTS_V2_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # Update a department via the public API (v2).
      #
      # @param id [Integer] Department ID
      # @param attrs [Hash] Department attributes to set
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def update_department_v2(id:, headers: {}, **attrs)
        put "#{DEPARTMENTS_V2_PATH}/#{id}", params: attrs.to_json,
                                            headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Delete a department via the public API (v2).
      #
      # @param id [Integer] Department ID
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def delete_department_v2(id:, headers: {})
        delete "#{DEPARTMENTS_V2_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CREATE
      # ──────────────────────────────────────────────

      # Create a new department via the private API.
      #
      # @param name [String] Name of the department (required, 1-255 chars)
      # @param description [String, nil] Description about the department
      # @param head_user_id [Integer, nil] ID of the department head (ITSM only)
      # @param prime_user_id [Integer, nil] ID of the prime user (ITSM only)
      # @param domains [Array<String>, nil] Email domains associated with the department (ITSM only)
      # @param custom_fields [Hash, nil] Custom fields specific to the department
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters to merge into the request body
      # @return [Hash, nil] Parsed JSON response body
      def create_department(name:, description: nil, head_user_id: nil, prime_user_id: nil,
                            domains: nil, custom_fields: nil, headers: {}, **extra_params)
        params = compact_params(
          name: name,
          description: description,
          head_user_id: head_user_id,
          prime_user_id: prime_user_id,
          domains: domains,
          custom_fields: custom_fields
        ).merge(extra_params)

        post DEPARTMENTS_PATH, params: params.to_json,
                               headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # LIST
      # ──────────────────────────────────────────────

      # List all departments with optional pagination and name filter.
      #
      # @param page [Integer, nil] Page number for pagination
      # @param per_page [Integer, nil] Number of results per page
      # @param name [String, nil] Filter departments by name
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_departments(page: nil, per_page: nil, name: nil, headers: {})
        get DEPARTMENTS_PATH, params: compact_params(page: page, per_page: per_page, name: name), headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # VIEW
      # ──────────────────────────────────────────────

      # Retrieve a single department by ID.
      #
      # @param id [Integer] ID of the department to retrieve
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_department(id:, headers: {})
        get "#{DEPARTMENTS_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE (full replacement)
      # ──────────────────────────────────────────────

      # Update an existing department via PUT (full replacement).
      #
      # @param id [Integer] ID of the department to update
      # @param attrs [Hash] Department attributes to set
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_department(id:, headers: {}, **attrs)
        put "#{DEPARTMENTS_PATH}/#{id}", params: attrs.to_json,
                                         headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE (partial / patch)
      # ──────────────────────────────────────────────

      # Partially update an existing department via PATCH.
      #
      # @param id [Integer] ID of the department to update
      # @param attrs [Hash] Department attributes to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def patch_department(id:, headers: {}, **attrs)
        patch "#{DEPARTMENTS_PATH}/#{id}", params: attrs.to_json,
                                           headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DELETE
      # ──────────────────────────────────────────────

      # Delete a department by ID.
      #
      # @param id [Integer] ID of the department to delete
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response body is empty on successful deletion (204)
      def delete_department(id:, headers: {})
        delete "#{DEPARTMENTS_PATH}/#{id}", headers: headers
        nil
      end

      # ──────────────────────────────────────────────
      # HEAD USER
      # ──────────────────────────────────────────────

      # Fetch the department head user details.
      #
      # @param id [Integer] ID of the department
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with head user details (id, name, email)
      def get_department_head(id:, headers: {})
        get "#{DEPARTMENTS_PATH}/#{id}/head-user", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # EXPORT CONFIGURATION
      # ──────────────────────────────────────────────

      # Get the export configuration for departments.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with export configuration
      def get_departments_export_config(headers: {})
        get "#{DEPARTMENTS_PATH}/configure_export", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # EXPORT
      # ──────────────────────────────────────────────

      # Trigger department export in CSV format.
      #
      # @param export_params [Hash] Export request parameters (fields, filters, etc.)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (e.g., { "success" => true })
      def export_departments(headers: {}, **export_params)
        post "#{DEPARTMENTS_PATH}/export", params: export_params.to_json,
                                           headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DEPARTMENT FIELDS
      # ──────────────────────────────────────────────

      # List all department fields (default and custom).
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with department_fields array
      def list_department_fields(headers: {})
        get DEPARTMENT_FIELDS_PATH, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CONVENIENCE / FACTORY METHODS
      # ──────────────────────────────────────────────

      # Build default department attributes suitable for creation.
      # Override any key by passing keyword arguments.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] Department attributes hash
      def default_department_attrs(**overrides)
        {
          name: "Department #{SecureRandom.hex(4)}",
          description: 'Auto-generated department for integration testing'
        }.merge(overrides)
      end

      # Create a department and return its parsed data, raising on failure.
      # Useful for setting up test prerequisites.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Department attributes (defaults are provided)
      # @return [Hash] The created department hash from the response
      # @raise [RuntimeError] If the creation request does not return 200
      def create_department!(headers:, **attrs)
        merged = default_department_attrs(**attrs)
        create_department(name: merged.delete(:name), headers: headers, **merged)
        parse_response_body!(expected_statuses: [200], resource_name: 'department')&.dig('department')
      end
    end
  end
end
