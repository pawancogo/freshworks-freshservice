# frozen_string_literal: true

require_relative 'base_api_helper'

# Announcement API Helper
#
# Provides helper methods for the Freshservice private Announcement API
# used by request specs (type: :request). Covers the CRUD endpoints exposed
# at /api/_/announcements on a private (cookie-authenticated) surface.
#
# API base path: /api/_/announcements
#
# Endpoints covered:
#   POST   /api/_/announcements        - Create an announcement
#   GET    /api/_/announcements/:id    - View a single announcement
#   PUT    /api/_/announcements/:id    - Update an announcement
#   DELETE /api/_/announcements/:id    - Delete an announcement
#
# Usage:
#   Include this module in a request spec and call the helper methods after
#   setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Announcements', type: :request do
#     include Integration::AnnouncementApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'creates an announcement' do
#       body = create_announcement(attrs: { title: 'Test', body_html: '<p>Hi</p>' }, headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(body['announcement']['title']).to eq('Test')
#     end
#   end
module Integration
  module AnnouncementApiHelper
    include Integration::BaseApiHelper

    ANNOUNCEMENTS_PATH = '/api/_/announcements'

    # Create an announcement.
    #
    # @param attrs [Hash] Announcement attributes (title, body_html, visibility, visible_from, workspace_id, ...)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def create_announcement(attrs:, headers: {})
      post ANNOUNCEMENTS_PATH,
           params: { announcement: attrs }.to_json,
           headers: headers
      parse_response_body
    end

    # Retrieve a single announcement by ID.
    #
    # @param id [Integer] ID of the announcement
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def view_announcement(id:, headers: {})
      get "#{ANNOUNCEMENTS_PATH}/#{id}", headers: headers
      parse_response_body
    end

    # Update an announcement.
    #
    # @param id [Integer] ID of the announcement to update
    # @param attrs [Hash] Fields to change (title, body_html, visibility, visible_from, workspace_id, ...)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def update_announcement(id:, attrs:, headers: {})
      put "#{ANNOUNCEMENTS_PATH}/#{id}",
          params: { announcement: attrs }.to_json,
          headers: headers
      parse_response_body
    end

    # Delete an announcement.
    #
    # @param id [Integer] ID of the announcement to delete
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil] No content expected on 204
    def delete_announcement(id:, headers: {})
      delete "#{ANNOUNCEMENTS_PATH}/#{id}", headers: headers
      parse_response_body
    end
  end
end
