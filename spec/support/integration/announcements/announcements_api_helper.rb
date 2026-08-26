# frozen_string_literal: true

require_relative '../base_api_helper'
# Loaded before user_management/* alphabetically; explicit require so
# Integration::UserManagement::DepartmentApiHelper is defined for `include`.
require_relative '../user_management/department_api_helper'

# Announcements API Helper
#
# Provides helper methods for announcement private API operations
# used in request specs (type: :request). Wraps CRUD and ancillary
# endpoints for the Freshservice private announcements API.
#
# API Base Path: /api/_/announcements
#
# Endpoints covered:
#   POST   /api/_/announcements            - Create Announcement
#   GET    /api/_/announcements            - List Announcements
#   GET    /api/_/announcements/:id        - View Announcement
#   PUT    /api/_/announcements/:id        - Update Announcement
#   DELETE /api/_/announcements/:id        - Delete Announcement
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Announcements Private API', type: :request do
#     include Integration::Announcements::AnnouncementsApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'creates an announcement' do
#       create_announcement(title: 'Test', body_html: '<p>test</p>',
#                           visibility: 'everyone', visible_from: Time.current.iso8601,
#                           headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Announcements
    module AnnouncementsApiHelper
      include Integration::BaseApiHelper
      include Integration::UserManagement::DepartmentApiHelper

      RESOURCE_PATH = '/api/_/announcements'

      # Omit Content-Type for GET so Rails does not merge a JSON body
      # into params (avoids "announcement" invalid_field).
      GET_HEADERS_EXCEPT = %w[Content-Type CONTENT_TYPE].freeze

      # ──────────────────────────────────────────────
      # CREATE
      # ──────────────────────────────────────────────

      # Create a new announcement via the private API.
      #
      # @param title [String] Announcement title
      # @param body_html [String] Announcement body HTML
      # @param visibility [String] Visibility scope
      # @param visible_from [String] Start date/time
      # @param visible_till [String, nil] End date/time
      # @param send_email [Boolean, nil] Whether to send email
      # @param additional_emails [Array<String>, nil] Extra email recipients
      # @param visible_in_portal [Boolean, nil] Show in portal
      # @param additional_config [Hash, nil] Slack/email_all_audience config
      # @param agent_groups [Array<Integer>, nil] Agent group IDs
      # @param groups [Array<Integer>, nil] Requester group IDs
      # @param departments [Array<Integer>, nil] Department IDs
      # @param grouped_visibility_options [String, nil] Grouped visibility option
      # @param headers [Hash] HTTP headers
      # @param extra_params [Hash] Additional parameters
      # @return [Hash, nil] Parsed JSON response body
      def create_announcement(title:, body_html:, visibility:, visible_from:,
                              visible_till: nil, send_email: nil,
                              additional_emails: nil, visible_in_portal: nil,
                              additional_config: nil, agent_groups: nil,
                              groups: nil, departments: nil,
                              grouped_visibility_options: nil,
                              headers: {}, **extra_params)
        params = compact_params(
          title: title,
          body_html: body_html,
          visibility: visibility,
          visible_from: visible_from,
          visible_till: visible_till,
          send_email: send_email,
          additional_emails: additional_emails,
          visible_in_portal: visible_in_portal,
          additional_config: additional_config,
          agent_groups: agent_groups,
          groups: groups,
          departments: departments,
          grouped_visibility_options: grouped_visibility_options
        ).merge(extra_params)

        post RESOURCE_PATH, params: params.to_json,
                                 headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # LIST
      # ──────────────────────────────────────────────

      # List announcements with optional include param.
      #
      # @param include_param [String, nil] Sideloaded resources (e.g. 'user,group,department,agent_group')
      # @param state [String, nil] Filter by state ('active', 'scheduled', 'archived')
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_announcements(include_param: nil, state: nil, headers: {})
        params = compact_params(include: include_param, state: state)
        get_headers = strip_content_type(headers)
        get RESOURCE_PATH, params: params, headers: get_headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # VIEW
      # ──────────────────────────────────────────────

      # Retrieve a single announcement by ID.
      #
      # @param id [Integer] Announcement ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def view_announcement(id:, headers: {})
        get_headers = strip_content_type(headers)
        get "#{RESOURCE_PATH}/#{id}", headers: get_headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE
      # ──────────────────────────────────────────────

      # Update an existing announcement via PUT.
      #
      # @param id [Integer] Announcement ID
      # @param headers [Hash] HTTP headers
      # @param attrs [Hash] Announcement attributes to update
      # @return [Hash, nil] Parsed JSON response body
      def update_announcement(id:, headers: {}, **attrs)
        put "#{RESOURCE_PATH}/#{id}", params: attrs.to_json,
                                           headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DELETE
      # ──────────────────────────────────────────────

      # Delete an announcement by ID.
      #
      # @param id [Integer] Announcement ID
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_announcement(id:, headers: {})
        delete "#{RESOURCE_PATH}/#{id}", headers: headers
        nil
      end

      # ──────────────────────────────────────────────
      # CONVENIENCE
      # ──────────────────────────────────────────────

      # Create an announcement and return its data, raising on failure.
      #
      # @param headers [Hash] HTTP headers
      # @param attrs [Hash] Announcement attributes
      # @return [Hash] Created announcement hash
      # @raise [RuntimeError] If creation fails
      def create_announcement!(headers:, **attrs)
        create_announcement(**attrs, headers: headers)
        parse_response_body!(expected_statuses: [200], resource_name: 'announcement')
          &.dig('announcement')
      end

      # Create a base announcement with common defaults for test setup.
      #
      # @param visibility [String] Visibility scope (default: 'everyone')
      # @param extra [Hash] Additional params to merge
      # @param headers [Hash] HTTP headers
      # @return [Integer] Created announcement ID
      def create_base_announcement(visibility: 'everyone', extra: {}, headers: {})
        attrs = {
          title: "Test Announcement #{SecureRandom.hex(4)}",
          body_html: '<p>Testing1</p>',
          visibility: visibility,
          visible_from: 1.hour.from_now.iso8601
        }.merge(extra)
        ann = create_announcement!(headers: headers, **attrs)
        ann['id']
      end

      # ──────────────────────────────────────────────
      # DEPARTMENT FORM SETUP
      # ──────────────────────────────────────────────

      # Ensure a DepartmentForm exists for the account so department
      # creation does not fail with a 500 due to missing form.
      #
      # @param account [Account] The account to check
      # @return [void]
      def ensure_department_form_exists(account)
        unless account.department_forms.exists?
          field_params = [
            { label: 'Department Name',
              type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
              default: true, name: 'name', required: true, id: SecureRandom.hex(18) },
            { label: 'Description',
              type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph],
              default: true, name: 'description', id: SecureRandom.hex(18) },
            { label: 'Department Head',
              type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
              default: true, name: 'head_name', id: SecureRandom.hex(18) },
            { label: 'Prime User',
              type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
              default: true, name: 'prime_user_name', id: SecureRandom.hex(18) }
          ]
          account.department_forms.create!(name: 'Default Department Form', fields: field_params)
        end
        account.clear_department_form_from_cache
      end

      # ──────────────────────────────────────────────
      # DEPARTMENT HELPER
      # ──────────────────────────────────────────────

      # Create a department via the DepartmentApiHelper and return its ID.
      #
      # @param suffix [String] Unique suffix for department name
      # @param headers [Hash] HTTP headers
      # @return [Integer] Department ID
      def ensure_department_id(suffix, headers: {})
        dept = create_department!(headers: headers, name: "dept_#{suffix}")
        dept['id']
      end

      private

      # Strip Content-Type headers for GET requests to avoid
      # Rails treating an empty body as JSON params.
      def strip_content_type(hdrs)
        hdrs.reject { |k, _| GET_HEADERS_EXCEPT.include?(k) }
      end
    end
  end
end
