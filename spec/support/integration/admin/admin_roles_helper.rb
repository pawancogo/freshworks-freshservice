# frozen_string_literal: true

require_relative '../base_api_helper'

# Admin Roles Helper
#
# Provides helper methods for admin web role operations used in request specs.
# The admin roles endpoints are web form endpoints (not JSON API).
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Auth Check', type: :request do
#     include Integration::Admin::AdminRolesHelper
#
#     it 'creates a role via admin web' do
#       create_admin_role(name: "TestRole_#{SecureRandom.hex(4)}", headers: auth_headers)
#       expect(response.status).to be < 400
#     end
#   end

module Integration
  module Admin
    module AdminRolesHelper
      include Integration::BaseApiHelper

      ADMIN_ROLES_PATH = '/admin/roles'

      # Create a role via admin web endpoint (POST /admin/roles).
      #
      # Admin web controllers use respond_to { format.html } so requests must
      # NOT carry JSON Accept/Content-Type headers. This helper extracts only
      # the HTTP_COOKIE from the supplied headers to ensure form-encoded
      # params and HTML format negotiation.
      #
      # @param name [String] Role name (required)
      # @param description [String, nil] Role description
      # @param modules_scope [Hash, nil] Modules scope (e.g. { tickets_scope: 2 })
      # @param privilege_list [Array<String>, nil] Privilege tokens
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [nil] Response is set on the request spec's response object
      def create_admin_role(name:, description: nil, modules_scope: nil, privilege_list: nil, headers: {})
        params = { role: { name: name } }
        params[:role][:description] = description if description
        params[:role][:modules_scope] = modules_scope if modules_scope
        params[:role][:privilege_list] = privilege_list if privilege_list

        cookie = headers['HTTP_COOKIE']
        web_headers = cookie ? { 'HTTP_COOKIE' => cookie } : {}
        post ADMIN_ROLES_PATH, params: params, headers: web_headers
        nil
      end
    end
  end
end
