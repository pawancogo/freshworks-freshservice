# frozen_string_literal: true

# Integration test helpers for the Groups API
#
# These helpers create, read, update, and delete agent groups through the
# actual API endpoints instead of directly building objects in the database.
# This follows the integration test Core Principle Rule 1: set up data via API.
#
# Endpoints covered (from freshservice-private.yaml):
#   POST   /api/_/groups                                   — Create Agent Group
#   GET    /api/_/groups                                   — List Agent Groups (paginated)
#   GET    /api/_/groups/:id                               — View Agent Group
#   PUT    /api/_/groups/:id                               — Update Agent Group
#   DELETE /api/_/groups/:id                               — Delete Agent Group
#   GET    /api/_/groups/:id/agents                        — Get group agent IDs
#   GET    /api/_/groups/:id/agents_with_details           — Get group agents with details
#   GET    /api/_/groups/autocomplete                      — Search/autocomplete groups
#   GET    /api/_/groups/all_groups                        — List all groups (all workspaces)
#   PUT    /api/_/groups/:id/notify_msteam_association     — Notify restricted group leader (MS Teams)
#   PUT    /api/_/groups/:id/restricted_group_approval_remainder — Send approval reminder
#   PUT    /api/_/groups/:id/restricted_group_approval_cancel    — Cancel pending approval
#
# Usage:
#   Include this module in your integration spec and ensure `headers` has been
#   set up with proper Authorization before calling these methods.
#
#   RSpec.describe 'My Groups Test', type: :request do
#     include Integration::Groups::GroupsApiHelper
#
#     let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:headers)    { {} }
#
#     before do
#       make_account_current
#       headers['Authorization'] = generate_authorization_header(admin_user)
#     end
#
#     it 'creates a group via API' do
#       group = create_group_via_api(name: 'Support Team')
#       expect(group['name']).to eq('Support Team')
#       expect(group['id']).to be_a(Integer)
#     end
#
#     it 'creates a group with members and verifies via GET' do
#       agent_id = Agent.first.user_id
#       group = create_group_via_api(name: 'Dev Team', members: [agent_id])
#       fetched = get_group_via_api(group['id'])
#       expect(fetched['group']['members']).to include(agent_id)
#     end
#   end

module Integration
  module Groups
    module GroupsApiHelper
      GROUPS_API_PATH = '/api/_/groups'

      # ---------------------------------------------------------------------------
      # Create
      # ---------------------------------------------------------------------------

      # Create an agent group via POST /api/_/groups.
      #
      # Wraps the call in Sidekiq::Testing.fake! to suppress background jobs during
      # data setup.  Returns the persisted Group model object.
      #
      # @param attrs [Hash] Group attributes (all optional except name has a default)
      #   :name               [String]         Group name (default: Faker generated)
      #   :description         [String]         Description (default: Faker paragraph)
      #   :members             [Array<Integer>] Agent user IDs as members
      #   :observers           [Array<Integer>] Agent user IDs as observers
      #   :leaders             [Array<Integer>] Agent user IDs as leaders
      #   :escalate_to         [Integer]        User ID for escalation contact
      #   :unassigned_for      [String]         Escalation time (30m|1h|2h|4h|12h|1d|2d|3d)
      #   :business_hours_id   [Integer]        Business calendar ID
      #   :auto_ticket_assign  [Boolean]        Enable round-robin (requires feature)
      #   :restricted          [Boolean]        Whether group is restricted
      #   :approval_required   [Boolean]        Whether membership changes need approval
      #   :workspace_id        [Integer]        Workspace display ID
      # @return [Hash] Parsed JSON group hash  { "id" => N, "name" => "...", ... }
      def create_group_via_api(headers:, workspace_id: nil, **attrs)
        ws_id = workspace_id || Workspace.current&.display_id || Workspace.primary_workspace_display_id
        endpoint = "/ws/#{ws_id}/admin/agent_groups.json"

        group_params = {
          name: attrs[:name] || "#{Faker::Team.name} #{SecureRandom.hex(4)}",
          description: attrs[:description] || Faker::Lorem.paragraph,
          business_function: attrs[:business_function] || 'others'
        }.merge(attrs.except(:name, :description, :business_function, :workspace_id))

        post endpoint, params: group_params.to_json, headers: headers

        parse_response_body
      end

      # Create a group via POST and raise on failure.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Group attributes (see create_group_via_api for details)
      # @return [Hash] Parsed JSON group hash
      # @raise [RuntimeError] If group creation fails
      def create_group_via_api!(headers:, **attrs)
        json = create_group_via_api(headers: headers, **attrs)
        raise "Group creation failed (#{response.status}): #{response.body}" unless response.status.in?([200, 201, 202])

        json['group']
      end

      # ---------------------------------------------------------------------------
      # Read
      # ---------------------------------------------------------------------------

      # Retrieve a single agent group via GET /api/_/groups/:id.
      #
      # @param group_id [Integer] The group ID
      # @return [Hash] Parsed JSON response body  { "group" => { "id" => ..., ... } }
      def get_group_via_api(group_id)
        get "#{GROUPS_API_PATH}/#{group_id}", headers: headers

        expect(response).to have_http_status(:ok),
                            "GET group #{group_id} failed (#{response.status}): #{response.body}"

        JSON.parse(response.body)
      end

      # List agent groups (paginated) via GET /api/_/groups.
      #
      # @param params [Hash] Query parameters (:page, :per_page)
      # @return [Hash] Parsed JSON  { "groups" => [ ... ] }
      def list_groups_via_api(params = {})
        get GROUPS_API_PATH, params: params, headers: headers

        expect(response).to have_http_status(:ok),
                            "List groups failed (#{response.status}): #{response.body}"

        JSON.parse(response.body)
      end

      # List all agent groups across all workspaces via GET /api/_/groups/all_groups.
      #
      # @return [Hash] Parsed JSON  { "groups" => [ ... ] }
      def list_all_groups_via_api
        get "#{GROUPS_API_PATH}/all_groups", headers: headers

        expect(response).to have_http_status(:ok),
                            "List all groups failed (#{response.status}): #{response.body}"

        JSON.parse(response.body)
      end

      # Get agent user IDs belonging to a group via GET /api/_/groups/:id/agents.
      #
      # @param group_id [Integer] The group ID
      # @return [Array<Hash>] Array of agent stubs  [ { "id" => N, "name" => "..." }, ... ]
      def get_group_agents_via_api(group_id)
        get "#{GROUPS_API_PATH}/#{group_id}/agents", headers: headers

        expect(response).to have_http_status(:ok),
                            "GET group agents for #{group_id} failed (#{response.status}): #{response.body}"

        JSON.parse(response.body)
      end

      # Get agents with full details for a group via
      # GET /api/_/groups/:id/agents_with_details.
      #
      # @param group_id [Integer] The group ID
      # @return [Hash] Parsed JSON  { "agents" => [ { "id" => N, "name" => "...", "email" => "...", ... } ] }
      def get_group_agents_with_details_via_api(group_id)
        get "#{GROUPS_API_PATH}/#{group_id}/agents_with_details", headers: headers

        expect(response).to have_http_status(:ok),
                            "GET group agents_with_details for #{group_id} " \
                            "failed (#{response.status}): #{response.body}"

        JSON.parse(response.body)
      end

      # Search / autocomplete groups via GET /api/_/groups/autocomplete.
      #
      # @param query [String] Search term (matched against group names)
      # @return [Hash] Parsed JSON  { "groups" => [ { "id" => N, "value" => "..." }, ... ] }
      def search_groups_via_api(query)
        get "#{GROUPS_API_PATH}/autocomplete", params: { q: query }, headers: headers

        expect(response).to have_http_status(:ok),
                            "Search groups failed (#{response.status}): #{response.body}"

        JSON.parse(response.body)
      end

      # ---------------------------------------------------------------------------
      # Update
      # ---------------------------------------------------------------------------

      # Update an agent group via PUT /api/_/groups/:id.
      #
      # Wraps the call in Sidekiq::Testing.fake! to suppress background jobs.
      # Returns the reloaded Group model.
      #
      # @param group_id [Integer] The group ID to update
      # @param attrs    [Hash]    Attributes to update (same keys as create)
      # @return [Hash] Parsed JSON group hash  { "id" => N, "name" => "...", ... }
      def update_group_via_api(group_id, attrs = {})
        Sidekiq::Testing.fake! do
          put "#{GROUPS_API_PATH}/#{group_id}", params: attrs.to_json, headers: headers
        end

        expect(response).to have_http_status(:ok).or(have_http_status(:accepted)),
                            "Update group #{group_id} failed (#{response.status}): #{response.body}"

        JSON.parse(response.body)['group']
      end

      # ---------------------------------------------------------------------------
      # Delete
      # ---------------------------------------------------------------------------

      # Delete an agent group via DELETE /api/_/groups/:id.
      #
      # Wraps the call in Sidekiq::Testing.fake! to suppress background jobs.
      #
      # @param group_id [Integer] The group ID to delete
      # @return [void]
      def delete_group_via_api(group_id)
        Sidekiq::Testing.fake! do
          delete "#{GROUPS_API_PATH}/#{group_id}", headers: headers
        end

        expect(response).to have_http_status(:no_content).or(have_http_status(:accepted)),
                            "Delete group #{group_id} failed (#{response.status}): #{response.body}"
      end

      # ---------------------------------------------------------------------------
      # Restricted group operations
      # ---------------------------------------------------------------------------

      # Notify a restricted group's leader about MS Teams association via
      # PUT /api/_/groups/:id/notify_msteam_association.
      #
      # @param group_id   [Integer] The group ID
      # @param team_name  [String]  MS Teams team name
      # @param associated [Boolean] Whether the group is being associated or disassociated
      # @return [Hash] Parsed JSON  { "notified" => true|false }
      def notify_msteam_association_via_api(group_id, team_name:, associated:)
        params = { team_name: team_name, associated: associated }

        Sidekiq::Testing.fake! do
          put "#{GROUPS_API_PATH}/#{group_id}/notify_msteam_association",
              params: params.to_json, headers: headers
        end

        expect(response).to have_http_status(:ok),
                            "Notify MS Team association for group #{group_id} " \
                            "failed (#{response.status}): #{response.body}"

        JSON.parse(response.body)
      end

      # Send an approval reminder for a restricted group membership change via
      # PUT /api/_/groups/:id/restricted_group_approval_remainder.
      #
      # @param group_id            [Integer] The group ID
      # @param approval_mapping_id [Integer] The approval mapping ID to send reminder for
      # @return [Hash] Parsed JSON  { "reminder_sent" => true|false }
      def restricted_group_approval_reminder_via_api(group_id, approval_mapping_id:)
        params = { approval_mapping_id: approval_mapping_id }

        Sidekiq::Testing.fake! do
          put "#{GROUPS_API_PATH}/#{group_id}/restricted_group_approval_remainder",
              params: params.to_json, headers: headers
        end

        expect(response).to have_http_status(:ok),
                            "Approval reminder for group #{group_id} failed (#{response.status}): #{response.body}"

        JSON.parse(response.body)
      end

      # Cancel a pending approval for a restricted group membership change via
      # PUT /api/_/groups/:id/restricted_group_approval_cancel.
      #
      # @param group_id            [Integer] The group ID
      # @param approval_mapping_id [Integer] The approval mapping ID to cancel
      # @return [void]
      def restricted_group_approval_cancel_via_api(group_id, approval_mapping_id:)
        params = { approval_mapping_id: approval_mapping_id }

        Sidekiq::Testing.fake! do
          put "#{GROUPS_API_PATH}/#{group_id}/restricted_group_approval_cancel",
              params: params.to_json, headers: headers
        end

        expect(response).to have_http_status(:ok),
                            "Approval cancel for group #{group_id} failed (#{response.status}): #{response.body}"
      end
    end
  end
end
