# frozen_string_literal: true

require_relative '../base_api_helper'

# Releases API Helper
#
# Provides helper methods for release management API operations used in
# request specs (type: :request). Combines both the public v2 API for
# core CRUD and the private API for extended functionality.
#
# Public API Base Path:  /api/v2/releases
# Private API Base Path: /api/_/releases
#
# Endpoint categories covered (from freshservice.yml / freshservice-private.yml):
#
#   ── Public API (v2) ──
#   Core CRUD          - create, list, get, update, delete releases
#   Form Fields        - list release form fields
#   Notes              - list, create, get, update, delete notes on a release
#   Tasks (v2)         - list, create, get, update, delete tasks on a release
#   Time Entries (v2)  - list, create, get, update, delete time entries on a release
#
#   ── Private API (_) ──
#   Restore            - restore a deleted release
#   Headers            - list, update personalised columns
#   Export             - export releases
#   Release Filters    - list, create, get, update, delete, star, unstar
#   Watchers           - list, add, unwatch, unwatch-multiple
#   Adjacent Items     - get adjacent release items
#   Changes            - list, associate, disassociate
#   Assets             - list, associate, detach
#   Planning Fields    - list, create, update, delete
#   Activities         - list
#   Tasks (private)    - update dependency, update sequencing
#   Time Entry Toggle  - toggle timer on/off
#   Bulk Operations    - delete-multiple, delete-forever, empty-trash, pick-up,
#                        assign-multiple, restore-multiple, move-workspace
#   Quick Action       - list quick actions
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Releases API', type: :request do
#     include Integration::Core::ReleasesApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists releases' do
#       list_releases(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Core
    module ReleasesApiHelper
      include Integration::BaseApiHelper

      RELEASES_V2_PATH       = '/api/v2/releases'
      RELEASES_PATH          = '/api/_/releases'
      RELEASE_FORM_FIELDS    = '/api/v2/release_form_fields'
      RELEASE_FILTERS_PATH   = '/api/_/release-filters'

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CORE CRUD
      # ════════════════════════════════════════════════════════════════

      # Create a new release.
      #
      # @param subject [String] Subject of the release
      # @param description [String, nil] HTML description (if supported)
      # @param agent_id [Integer, nil] Assigned agent
      # @param group_id [Integer, nil] Assigned agent group
      # @param priority [Integer, nil] 1=Low, 2=Medium, 3=High, 4=Urgent
      # @param status [Integer, nil] 1=Open, 2=On hold, 3=In Progress, 4=Incomplete, 5=Completed
      # @param release_type [Integer, nil] 1=minor, 2=standard, 3=major, 4=emergency
      # @param planned_start_date [String, nil] ISO 8601 datetime
      # @param planned_end_date [String, nil] ISO 8601 datetime
      # @param department_id [Integer, nil] Initiating department
      # @param category [String, nil] Category
      # @param sub_category [String, nil] Sub-category
      # @param item_category [String, nil] Item category
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters
      # @return [Hash, nil] Parsed JSON response body
      def create_release(subject:, description: nil, agent_id: nil, group_id: nil,
                         priority: nil, status: nil, release_type: nil,
                         planned_start_date: nil, planned_end_date: nil,
                         department_id: nil, category: nil, sub_category: nil,
                         item_category: nil, headers: {}, **extra_params)
        params = compact_params(
          subject: subject, description: description, agent_id: agent_id,
          group_id: group_id, priority: priority, status: status,
          release_type: release_type, planned_start_date: planned_start_date,
          planned_end_date: planned_end_date, department_id: department_id,
          category: category, sub_category: sub_category, item_category: item_category
        ).merge(extra_params)

        post RELEASES_V2_PATH, params: params.to_json, headers: headers
        parse_response_body
      end

      # List all releases with optional filters and pagination.
      #
      # @param updated_since [String, nil] ISO 8601 datetime filter
      # @param page [Integer, nil] Page number (default: 1)
      # @param per_page [Integer, nil] Results per page (default: 30)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_releases(updated_since: nil, page: nil, per_page: nil, headers: {})
        query_params = compact_params(
          updated_since: updated_since, page: page, per_page: per_page
        )

        get RELEASES_V2_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # Retrieve a single release by ID.
      #
      # @param release_id [Integer] ID of the release
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_release(release_id:, headers: {})
        get "#{RELEASES_V2_PATH}/#{release_id}", headers: headers
        parse_response_body
      end

      # Update an existing release.
      #
      # @param release_id [Integer] ID of the release to update
      # @param attrs [Hash] Release attributes to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_release(release_id:, headers: {}, **attrs)
        put "#{RELEASES_V2_PATH}/#{release_id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # Delete a release by ID.
      #
      # @param release_id [Integer] ID of the release to delete
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_release(release_id:, headers: {})
        delete "#{RELEASES_V2_PATH}/#{release_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — FORM FIELDS
      # ════════════════════════════════════════════════════════════════

      # List release form fields.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with release_fields array
      def list_release_form_fields(headers: {})
        get RELEASE_FORM_FIELDS, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — NOTES
      # ════════════════════════════════════════════════════════════════

      # List notes on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 30)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_release_notes(release_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{RELEASES_V2_PATH}/#{release_id}/notes", params: query_params, headers: headers
        parse_response_body
      end

      # Create a note on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param body [Hash] Note content (body, body_html, notify_emails, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_release_note(release_id:, body:, headers: {})
        post "#{RELEASES_V2_PATH}/#{release_id}/notes", params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific note on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param note_id [Integer] ID of the note
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_release_note(release_id:, note_id:, headers: {})
        get "#{RELEASES_V2_PATH}/#{release_id}/notes/#{note_id}", headers: headers
        parse_response_body
      end

      # Update a note on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param note_id [Integer] ID of the note
      # @param body [Hash] Updated note content
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_release_note(release_id:, note_id:, body:, headers: {})
        put "#{RELEASES_V2_PATH}/#{release_id}/notes/#{note_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a note on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param note_id [Integer] ID of the note
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_release_note(release_id:, note_id:, headers: {})
        delete "#{RELEASES_V2_PATH}/#{release_id}/notes/#{note_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — TASKS
      # ════════════════════════════════════════════════════════════════

      # List tasks on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 10)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_release_tasks(release_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{RELEASES_V2_PATH}/#{release_id}/tasks", params: query_params, headers: headers
        parse_response_body
      end

      # Create a task on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param body [Hash] Task details (title, description, due_date, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_release_task(release_id:, body:, headers: {})
        post "#{RELEASES_V2_PATH}/#{release_id}/tasks", params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific task on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param task_id [Integer] ID of the task
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_release_task(release_id:, task_id:, headers: {})
        get "#{RELEASES_V2_PATH}/#{release_id}/tasks/#{task_id}", headers: headers
        parse_response_body
      end

      # Update a task on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param task_id [Integer] ID of the task
      # @param body [Hash] Updated task details
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_release_task(release_id:, task_id:, body:, headers: {})
        put "#{RELEASES_V2_PATH}/#{release_id}/tasks/#{task_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a task on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param task_id [Integer] ID of the task
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_release_task(release_id:, task_id:, headers: {})
        delete "#{RELEASES_V2_PATH}/#{release_id}/tasks/#{task_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — TIME ENTRIES
      # ════════════════════════════════════════════════════════════════

      # List time entries on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 10)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_release_time_entries(release_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{RELEASES_V2_PATH}/#{release_id}/time_entries", params: query_params, headers: headers
        parse_response_body
      end

      # Create a time entry on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param body [Hash] Time entry details (agent_id, time_spent, note, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_release_time_entry(release_id:, body:, headers: {})
        post "#{RELEASES_V2_PATH}/#{release_id}/time_entries",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific time entry on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param time_entry_id [Integer] ID of the time entry
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_release_time_entry(release_id:, time_entry_id:, headers: {})
        get "#{RELEASES_V2_PATH}/#{release_id}/time_entries/#{time_entry_id}", headers: headers
        parse_response_body
      end

      # Update a time entry on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param time_entry_id [Integer] ID of the time entry
      # @param body [Hash] Updated time entry details
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_release_time_entry(release_id:, time_entry_id:, body:, headers: {})
        put "#{RELEASES_V2_PATH}/#{release_id}/time_entries/#{time_entry_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a time entry on a release.
      #
      # @param release_id [Integer] ID of the release
      # @param time_entry_id [Integer] ID of the time entry
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_release_time_entry(release_id:, time_entry_id:, headers: {})
        delete "#{RELEASES_V2_PATH}/#{release_id}/time_entries/#{time_entry_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CONVENIENCE / FACTORY METHODS
      # ════════════════════════════════════════════════════════════════

      # Build default release attributes suitable for creation.
      # Override any key by passing keyword arguments.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] Release attributes hash
      def default_release_attrs(**overrides)
        {
          subject: "Release #{SecureRandom.hex(4)}",
          priority: 1,
          status: 1,
          release_type: 1
        }.merge(overrides)
      end

      # Create a release and return its parsed data, raising on failure.
      # Useful for setting up test prerequisites.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Release attributes (defaults are provided)
      # @return [Hash] The created release hash from the response
      # @raise [RuntimeError] If the creation request does not return 201
      def create_release!(headers:, **attrs)
        merged = default_release_attrs(**attrs)
        create_release(subject: merged.delete(:subject), headers: headers, **merged)
        parse_response_body!(expected_statuses: [201], resource_name: 'release')&.dig('release')
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — BELOW THIS LINE
      # ════════════════════════════════════════════════════════════════

      # ────────────────────────────────────────────────────────────────
      #  RESTORE
      # ────────────────────────────────────────────────────────────────

      # Restore a deleted release.
      #
      # @param release_id [Integer] Display ID of the release
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def restore_release(release_id:, headers: {})
        put "#{RELEASES_PATH}/#{release_id}/restore", params: {}.to_json, headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  HEADERS
      # ────────────────────────────────────────────────────────────────

      # List release headers for personalised column view.
      #
      # @param workspace_id [Integer, nil] Workspace ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_release_headers(workspace_id: nil, headers: {})
        get "#{RELEASES_PATH}/headers",
            params: compact_params(workspace_id: workspace_id), headers: headers
        parse_response_body
      end

      # Update release headers for personalised column view.
      #
      # @param body [Hash] Headers configuration (workspace_id, frozen_columns, columns)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_release_headers(body:, headers: {})
        post "#{RELEASES_PATH}/headers", params: body.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  EXPORT
      # ────────────────────────────────────────────────────────────────

      # Export releases.
      #
      # @param body [Hash] Export request body
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (202 Accepted)
      def export_releases(body:, headers: {})
        post "#{RELEASES_PATH}/export", params: body.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  BULK OPERATIONS
      # ────────────────────────────────────────────────────────────────

      # Delete multiple releases (soft delete).
      #
      # @param ids [String] Comma-separated release display IDs
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_multiple_releases(ids:, headers: {})
        delete "#{RELEASES_PATH}/delete-multiple",
               params: compact_params(ids: ids), headers: headers
        nil
      end

      # Permanently delete releases.
      #
      # @param ids [String] Comma-separated release display IDs
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_releases_forever(ids:, headers: {})
        delete "#{RELEASES_PATH}/delete-forever",
               params: compact_params(ids: ids), headers: headers
        nil
      end

      # Empty release trash.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def empty_release_trash(headers: {})
        delete "#{RELEASES_PATH}/empty-trash", headers: headers
        nil
      end

      # Pick up releases (assign to self).
      #
      # @param ids [Array<Integer>] Release IDs
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def pick_up_releases(ids:, headers: {})
        put "#{RELEASES_PATH}/pick-up", params: { ids: ids }.to_json, headers: headers
        nil
      end

      # Assign multiple releases.
      #
      # @param ids [Array<Integer>] Release IDs
      # @param owner_id [Integer] Agent ID to assign
      # @param group_id [Integer, nil] Group ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def assign_multiple_releases(ids:, owner_id:, group_id: nil, headers: {})
        body = compact_params(ids: ids, owner_id: owner_id, group_id: group_id)
        put "#{RELEASES_PATH}/assign-multiple", params: body.to_json, headers: headers
        nil
      end

      # Restore multiple deleted releases.
      #
      # @param ids [Array<Integer>] Release IDs
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def restore_multiple_releases(ids:, headers: {})
        put "#{RELEASES_PATH}/restore-multiple", params: { ids: ids }.to_json, headers: headers
        nil
      end

      # Move releases to another workspace.
      #
      # @param ids [Array<Integer>] Release IDs
      # @param workspace_id [Integer] Target workspace ID
      # @param owner_id [Integer, nil] New owner ID
      # @param group_id [Integer, nil] New group ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def move_releases_to_workspace(ids:, workspace_id:, owner_id: nil, group_id: nil, headers: {})
        body = compact_params(ids: ids, workspace_id: workspace_id, owner_id: owner_id, group_id: group_id)
        put "#{RELEASES_PATH}/move-workspace", params: body.to_json, headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  QUICK ACTION
      # ────────────────────────────────────────────────────────────────

      # Perform a quick action on a release (assign status/priority/group/agent).
      #
      # @param id [Integer] Release ID
      # @param assign [String] What to assign (e.g. 'status', 'priority', 'group', 'agent')
      # @param value [Integer] Value to set
      # @param sub_value [Integer, nil] Sub-value (e.g. agent ID when assigning group)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def release_quick_action(id:, assign:, value:, sub_value: nil, headers: {})
        body = compact_params(id: id, assign: assign, value: value, sub_value: sub_value)
        put "#{RELEASES_PATH}/quick-action", params: body.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  RELEASE FILTERS
      # ────────────────────────────────────────────────────────────────

      # List release filters.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with release_filters array
      def list_release_filters(headers: {})
        get RELEASE_FILTERS_PATH, headers: headers
        parse_response_body
      end

      # Create a release filter.
      #
      # @param body [Hash] Filter params (query_hash, name, order_by, order_type, visibility)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def create_release_filter(body:, headers: {})
        post RELEASE_FILTERS_PATH, params: body.to_json, headers: headers
        parse_response_body
      end

      # Get a release filter by ID.
      #
      # @param filter_id [Integer] Filter ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_release_filter(filter_id:, headers: {})
        get "#{RELEASE_FILTERS_PATH}/#{filter_id}", headers: headers
        parse_response_body
      end

      # Update a release filter.
      #
      # @param filter_id [Integer] Filter ID
      # @param body [Hash] Filter params to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_release_filter(filter_id:, body:, headers: {})
        put "#{RELEASE_FILTERS_PATH}/#{filter_id}", params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a release filter.
      #
      # @param filter_id [Integer] Filter ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_release_filter(filter_id:, headers: {})
        delete "#{RELEASE_FILTERS_PATH}/#{filter_id}", headers: headers
        nil
      end

      # Star a release filter.
      #
      # @param filter_id [Integer] Filter ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def star_release_filter(filter_id:, headers: {})
        put "#{RELEASE_FILTERS_PATH}/#{filter_id}/star", params: {}.to_json, headers: headers
        parse_response_body
      end

      # Unstar a release filter.
      #
      # @param filter_id [Integer] Filter ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def unstar_release_filter(filter_id:, headers: {})
        put "#{RELEASE_FILTERS_PATH}/#{filter_id}/unstar", params: {}.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  WATCHERS
      # ────────────────────────────────────────────────────────────────

      # List watchers for a release.
      #
      # @param release_id [Integer] Display ID of the release
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with watcher_ids array
      def list_release_watchers(release_id:, headers: {})
        get "#{RELEASES_PATH}/#{release_id}/watchers", headers: headers
        parse_response_body
      end

      # Add a watcher to a release.
      #
      # @param release_id [Integer] Display ID of the release
      # @param user_id [Integer] User ID to add as watcher
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def add_release_watcher(release_id:, user_id:, headers: {})
        post "#{RELEASES_PATH}/#{release_id}/watchers",
             params: { user_id: user_id }.to_json, headers: headers
        nil
      end

      # Unwatch a release (remove user as watcher).
      #
      # @param release_id [Integer] Display ID of the release
      # @param user_id [Integer] User ID to remove
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def unwatch_release(release_id:, user_id:, headers: {})
        delete "#{RELEASES_PATH}/#{release_id}/unwatch",
               params: compact_params(user_id: user_id), headers: headers
        nil
      end

      # Unwatch multiple releases.
      #
      # @param ids [Array<Integer>] Release IDs to unwatch
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def unwatch_multiple_releases(ids:, headers: {})
        put "#{RELEASES_PATH}/unwatch-multiple", params: { ids: ids }.to_json, headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  ADJACENT ITEMS
      # ────────────────────────────────────────────────────────────────

      # Get adjacent release items (previous/next).
      #
      # @param release_id [Integer] Display ID of the release
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON with previous_item / next_item
      def get_adjacent_releases(release_id:, headers: {})
        get "#{RELEASES_PATH}/#{release_id}/adjacent-items", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  ASSOCIATIONS — CHANGES
      # ────────────────────────────────────────────────────────────────

      # List changes associated with a release.
      #
      # @param release_id [Integer] Display ID of the release
      # @param filter [String] Filter type (e.g. 'list')
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_release_changes(release_id:, filter: 'list', headers: {})
        get "#{RELEASES_PATH}/#{release_id}/changes",
            params: compact_params(filter: filter), headers: headers
        parse_response_body
      end

      # Associate changes to a release.
      #
      # @param release_id [Integer] Display ID of the release
      # @param item_ids [Array<Integer>] Change IDs to associate (max 30)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def associate_changes_to_release(release_id:, item_ids:, headers: {})
        put "#{RELEASES_PATH}/#{release_id}/changes/associate",
            params: { item_ids: item_ids }.to_json, headers: headers
        parse_response_body
      end

      # Disassociate a change from a release.
      #
      # @param release_id [Integer] Display ID of the release
      # @param change_id [Integer] Display ID of the change
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def disassociate_change_from_release(release_id:, change_id:, headers: {})
        delete "#{RELEASES_PATH}/#{release_id}/changes/#{change_id}", headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  ASSOCIATIONS — ASSETS
      # ────────────────────────────────────────────────────────────────

      # List assets associated with a release.
      #
      # @param release_id [Integer] Display ID of the release
      # @param filter [String, nil] Optional filter (e.g. 'impacted_services')
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_release_assets(release_id:, filter: nil, headers: {})
        get "#{RELEASES_PATH}/#{release_id}/assets",
            params: compact_params(filter: filter), headers: headers
        parse_response_body
      end

      # Associate assets to a release.
      #
      # @param release_id [Integer] Display ID of the release
      # @param item_ids [Array<Integer>] Asset display IDs
      # @param cmdb_request_type [Integer, nil] Request type for impacted services flow
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def associate_assets_to_release(release_id:, item_ids:, cmdb_request_type: nil, headers: {})
        body = compact_params(item_ids: item_ids, cmdb_request_type: cmdb_request_type)
        put "#{RELEASES_PATH}/#{release_id}/assets/associate",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Detach assets from a release.
      #
      # @param release_id [Integer] Display ID of the release
      # @param cmdb_request_id [Integer] CMDB request ID
      # @param cmdb_request_type [Integer, nil] Request type for impacted services flow
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def detach_assets_from_release(release_id:, cmdb_request_id:, cmdb_request_type: nil, headers: {})
        body = compact_params(cmdb_request_id: cmdb_request_id, cmdb_request_type: cmdb_request_type)
        put "#{RELEASES_PATH}/#{release_id}/assets/detach",
            params: body.to_json, headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  PLANNING FIELDS
      # ────────────────────────────────────────────────────────────────

      # List planning fields for a release.
      #
      # @param release_id [Integer] Release ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with release_planning_fields
      def list_release_planning_fields(release_id:, headers: {})
        get "#{RELEASES_PATH}/#{release_id}/planning-fields", headers: headers
        parse_response_body
      end

      # Create a planning field for a release.
      #
      # @param release_id [Integer] Release ID
      # @param body [Hash] Planning field body
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def create_release_planning_field(release_id:, body:, headers: {})
        post "#{RELEASES_PATH}/#{release_id}/planning-fields",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # Update a planning field for a release.
      #
      # @param release_id [Integer] Release ID
      # @param planning_type [String] Planning field type (e.g. change_reason, change_plan)
      # @param body [Hash] Planning field body
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_release_planning_field(release_id:, planning_type:, body:, headers: {})
        put "#{RELEASES_PATH}/#{release_id}/planning-fields/#{planning_type}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a planning field from a release.
      #
      # @param release_id [Integer] Release ID
      # @param planning_type [String] Planning field type
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_release_planning_field(release_id:, planning_type:, headers: {})
        delete "#{RELEASES_PATH}/#{release_id}/planning-fields/#{planning_type}", headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  ACTIVITIES
      # ────────────────────────────────────────────────────────────────

      # List activities for a release.
      #
      # @param release_id [Integer] Release ID
      # @param start_token [String, nil] Pagination token
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_release_activities(release_id:, start_token: nil, headers: {})
        get "#{RELEASES_PATH}/#{release_id}/activities",
            params: compact_params(start_token: start_token), headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  TASKS (PRIVATE)
      # ────────────────────────────────────────────────────────────────

      # Update task dependency for a release.
      #
      # @param release_id [Integer] Release ID
      # @param dependency_type [Integer] 0=none, 1=sequential
      # @param retain_completed_tasks [Boolean, nil] Whether to retain completed tasks
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_release_task_dependency(release_id:, dependency_type:, retain_completed_tasks: nil, headers: {})
        body = compact_params(dependency_type: dependency_type, retain_completed_tasks: retain_completed_tasks)
        put "#{RELEASES_PATH}/#{release_id}/tasks/update-dependency",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Update task sequencing / reordering for a release.
      #
      # @param release_id [Integer] Release ID
      # @param body [Hash] Task reordering payload (TaskSequencePayload)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_release_task_sequencing(release_id:, body:, headers: {})
        put "#{RELEASES_PATH}/#{release_id}/tasks/update",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  TIME ENTRIES (PRIVATE)
      # ────────────────────────────────────────────────────────────────

      # Toggle timer for a release time entry.
      #
      # @param release_id [Integer] Release ID
      # @param time_entry_id [Integer] Time entry ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def toggle_release_time_entry_timer(release_id:, time_entry_id:, headers: {})
        put "#{RELEASES_PATH}/#{release_id}/time_entries/#{time_entry_id}/toggle-timer",
            params: {}.to_json, headers: headers
        parse_response_body
      end
    end
  end
end
