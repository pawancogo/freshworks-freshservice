# frozen_string_literal: true

module Integration
  module Portal
    # API helper for the Support Portal Users V2 private endpoint.
    #
    # Covers: GET /support/v2/users
    #         (Support::V2::UsersController#index)
    #
    # The endpoint is protected by:
    #   - Support::V2Path::JsonRequests route constraint (Accept: application/json required)
    #   - Support::V2::BaseController#require_login (Authlogic session cookie required)
    #
    # Both agents and requesters can access the endpoint; non-logged-in callers
    # receive HTTP 401 with an error message.
    #
    # Supported query parameters:
    #   agents   [Boolean] When true, returns all active agents (technicians)
    #   group_id [Integer] Filter agents to members of this group or CAB
    #   page     [Integer] Page number (default: 1)
    #   per_page [Integer] Results per page (default: 100)
    #
    # Response shape:
    #   { "users" => [{ "id", "name", "email", "agent", "group_ids" }, ...],
    #     "meta"  => { "current_page", "per_page", "total_pages", "total_entries" } }
    module SupportPortalUsersApiHelper
      include Integration::BaseApiHelper

      SUPPORT_PORTAL_V2_USERS_PATH = '/support/v2/users'
      PORTAL_HOST = 'localhost.freshgenie.com'

      # GET /support/v2/users with the given user's Authlogic session cookie.
      #
      # Merges the portal-specific headers (HTTP_HOST, HTTP_COOKIE) onto the
      # default request headers (Accept/Content-Type set by before(:each)).
      #
      # @param user   [User]  Authenticated user (agent or requester)
      # @param params [Hash]  Query params: :agents, :group_id, :page, :per_page
      # @return [Hash, nil]   Parsed JSON body
      def list_support_portal_users(user:, params: {})
        portal_headers = headers.merge(
          'HTTP_HOST'   => PORTAL_HOST,
          'HTTP_COOKIE' => generate_cookie(user)
        )
        get SUPPORT_PORTAL_V2_USERS_PATH, params: params, headers: portal_headers
        parse_response_body
      end

      # GET /support/v2/users without any session cookie (non-logged-in caller).
      # Expected to return HTTP 401.
      #
      # @param params [Hash] Query params
      # @return [Hash, nil] Parsed JSON body (typically includes 'error' key)
      def list_support_portal_users_as_guest(params: {})
        portal_headers = headers.merge('HTTP_HOST' => PORTAL_HOST)
        get SUPPORT_PORTAL_V2_USERS_PATH, params: params, headers: portal_headers
        parse_response_body
      end

      # Add an agent as a non-observer member of a group (or CAB).
      #
      # Creates an AgentGroup record with observer: false.  In the
      # Support::V2::UsersController, the agent_group_map queries
      # AgentGroup where observer: false, so only non-observer memberships
      # appear in the response's group_ids.
      #
      # @param user  [User]        The agent to add
      # @param group [Group-like]  A Helpdesk::Group or Itil::Cab record
      # @return [AgentGroup]       The created record
      def add_agent_as_group_member(user:, group:)
        AgentGroup.create!(
          user_id:    user.id,
          group_id:   group.id,
          account_id: user.account_id,
          observer:   false
        )
      end

      # Add an agent as an observer of a group (not a member).
      #
      # Observer records have observer: true and are intentionally EXCLUDED
      # from the support portal users response's group_ids.
      #
      # @param user  [User]        The agent
      # @param group [Group-like]  A Helpdesk::Group or Itil::Cab record
      # @return [AgentGroup]       The created record
      def add_agent_as_group_observer(user:, group:)
        AgentGroup.create!(
          user_id:    user.id,
          group_id:   group.id,
          account_id: user.account_id,
          observer:   true
        )
      end

      # Build the expected user hash as returned by UserBlueprint :support_v2_mobile view.
      #
      # @param user      [User]           The user
      # @param group_ids [Array<Integer>] Expected group_ids (non-observer memberships)
      # @return [Hash]
      def expected_portal_user_entry(user:, group_ids: [])
        {
          'id'        => user.id,
          'name'      => user.name,
          'email'     => user.email,
          'agent'     => user.agent?,
          'group_ids' => group_ids
        }
      end
    end
  end
end
