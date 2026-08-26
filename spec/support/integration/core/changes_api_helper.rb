# frozen_string_literal: true

require_relative '../base_api_helper'

# Changes API Helper
#
# Provides helper methods for change management API operations used in
# request specs (type: :request). Combines both the public v2 API for
# core CRUD and the private API for extended functionality.
#
# Public API Base Path:  /api/v2/changes
# Private API Base Path: /api/_/changes
#
# Endpoint categories covered:
#
#   ── Public API (v2) ──
#   Core CRUD          - create, list, get, update, delete changes
#   Notes              - list, create, get, update, delete notes on a change
#   Tasks (v2)         - list, create, get, update, delete tasks on a change
#   Time Entries (v2)  - list, create, get, update, delete time entries on a change
#   DevOps Filter      - list changes via devops associations
#
#   ── Private API (_) ──
#   Associations       - problems, tickets, releases (associate / disassociate / list / search)
#   Approvals          - list, create, cancel, resend, approval-content, CAB members, service owners, query
#   Planning Fields    - list, create, update, delete
#   Reviews            - get, create, update, delete
#   Tasks (private)    - update dependency, update sequencing
#   Watchers           - list, add, unwatch, unwatch-multiple
#   Assets             - list, associate, detach
#   Activities         - list, export
#   Collision          - detect asset collision
#   Tabs               - fetch tab counts
#   Search             - search changes
#   Templates          - list, search, get
#   Lifecycle          - matching lifecycle info
#   Headers            - list, update personalised columns
#   Export             - export changes
#   Bulk Operations    - delete-multiple, delete-forever, empty-trash, pick-up,
#                        assign-multiple, restore-multiple, move-workspace
#   Quick Action       - list quick actions
#   Adjacent Items     - get adjacent change items
#   Impacted Services  - refresh impacted services
#   DevOps             - pull requests and work items (associate / disassociate / list)
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Changes API', type: :request do
#     include Integration::Core::ChangesApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'searches changes' do
#       search_changes(search: 'ES3', headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Core
    module ChangesApiHelper
      include Integration::BaseApiHelper

      CHANGES_V2_PATH        = '/api/v2/changes'
      CHANGES_PATH           = '/api/_/changes'
      CHANGE_TEMPLATES_PATH  = '/api/_/change-templates'

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CORE CRUD
      # ════════════════════════════════════════════════════════════════

      # ────────────────────────────────────────────────────────────────
      #  CHANGES — CREATE
      # ────────────────────────────────────────────────────────────────

      # Create a new change request.
      #
      # @param subject [String] Subject of the change request
      # @param description [String, nil] HTML description
      # @param requester_id [Integer, nil] Initiator of the change
      # @param agent_id [Integer, nil] Assigned agent
      # @param group_id [Integer, nil] Assigned agent group
      # @param priority [Integer, nil] 1=Low, 2=Medium, 3=High, 4=Urgent
      # @param impact [Integer, nil] 1=Low, 2=Medium, 3=High
      # @param status [Integer, nil] 1=Open, 2=Planning, 3=Approval, 4=Pending Release, 5=Pending Review, 6=Closed
      # @param risk [Integer, nil] 1=Low, 2=Medium, 3=High, 4=Very High
      # @param change_type [Integer, nil] 1=Minor, 2=Standard, 3=Major, 4=Emergency
      # @param planned_start_date [String, nil] ISO 8601 datetime
      # @param planned_end_date [String, nil] ISO 8601 datetime
      # @param department_id [Integer, nil] Initiating department
      # @param category [String, nil] Category of the change
      # @param sub_category [String, nil] Sub-category
      # @param item_category [String, nil] Item category
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters
      # @return [Hash, nil] Parsed JSON response body
      def create_change(subject:, description: nil, requester_id: nil, agent_id: nil,
                        group_id: nil, priority: nil, impact: nil, status: nil,
                        risk: nil, change_type: nil, planned_start_date: nil,
                        planned_end_date: nil, department_id: nil, category: nil,
                        sub_category: nil, item_category: nil, headers: {}, **extra_params)
        change_attrs = compact_params(
          subject: subject, description: description, requester_id: requester_id,
          agent_id: agent_id, group_id: group_id, priority: priority, impact: impact,
          status: status, risk: risk, change_type: change_type,
          planned_start_date: planned_start_date, planned_end_date: planned_end_date,
          department_id: department_id, category: category, sub_category: sub_category,
          item_category: item_category
        ).merge(extra_params)

        # Change::ChangesController#build_object expects params[cname] where cname = params[:type].downcase ("change").
        # So the v2 API expects body: { "change" => attributes, "type" => "CHANGE" }; flat params would make params["change"] nil.
        # Use as: :json so Rack encodes the Hash and the app parses JSON (params: json_string alone is unreliable in request specs).
        body = { change: change_attrs, type: 'CHANGE' }
        post CHANGES_V2_PATH,
             params: body,
             headers: headers.except('Content-Type'),
             as: :json
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  CHANGES — LIST
      # ────────────────────────────────────────────────────────────────

      # List all changes with optional filters and pagination.
      #
      # @param filter_name [String, nil] Predefined filter
      #   (my_open, unassigned, closed, release_requested, deleted, all)
      # @param requester_id [Integer, nil] Filter by requester ID
      # @param email [String, nil] Filter by requester email
      # @param updated_since [String, nil] ISO 8601 datetime filter
      # @param page [Integer, nil] Page number (default: 1)
      # @param per_page [Integer, nil] Results per page (default: 30)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_changes(filter_name: nil, requester_id: nil, email: nil,
                       updated_since: nil, page: nil, per_page: nil, headers: {})
        query_params = compact_params(
          filter_name: filter_name, requester_id: requester_id, email: email,
          updated_since: updated_since, page: page, per_page: per_page
        )

        get CHANGES_V2_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  CHANGES — VIEW
      # ────────────────────────────────────────────────────────────────

      # Retrieve a single change by ID.
      #
      # @param change_id [Integer] ID of the change
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_change(change_id:, headers: {})
        get "#{CHANGES_V2_PATH}/#{change_id}", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  CHANGES — UPDATE
      # ────────────────────────────────────────────────────────────────

      # Update an existing change request.
      #
      # @param change_id [Integer] ID of the change to update
      # @param attrs [Hash] Change attributes to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_change(change_id:, headers: {}, **attrs)
        put "#{CHANGES_V2_PATH}/#{change_id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  CHANGES — DELETE
      # ────────────────────────────────────────────────────────────────

      # Delete a change by ID.
      #
      # @param change_id [Integer] ID of the change to delete
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_change(change_id:, headers: {})
        delete "#{CHANGES_V2_PATH}/#{change_id}", headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  CHANGES — FILTER VIA DEVOPS ASSOCIATIONS
      # ────────────────────────────────────────────────────────────────

      # List changes filtered by devops external entity IDs.
      #
      # @param body [Hash] Search request body
      # @param workspace_id [Integer, nil] Workspace ID filter
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_changes_via_devops(body:, workspace_id: nil, page: nil, per_page: nil, headers: {})
        query_params = compact_params(workspace_id: workspace_id, page: page, per_page: per_page)
        path = "#{CHANGES_V2_PATH}/filter-via-devops-association"
        path = "#{path}?#{query_params.to_query}" if query_params.present?
        post path, params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — NOTES
      # ════════════════════════════════════════════════════════════════

      # List notes on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 30)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_notes(change_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{CHANGES_V2_PATH}/#{change_id}/notes", params: query_params, headers: headers
        parse_response_body
      end

      # Create a note on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param body [Hash] Note content (body, body_html, notify_emails, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_change_note(change_id:, body:, headers: {})
        post "#{CHANGES_V2_PATH}/#{change_id}/notes", params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific note on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param note_id [Integer] ID of the note
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_change_note(change_id:, note_id:, headers: {})
        get "#{CHANGES_V2_PATH}/#{change_id}/notes/#{note_id}", headers: headers
        parse_response_body
      end

      # Update a note on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param note_id [Integer] ID of the note
      # @param body [Hash] Updated note content
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_change_note(change_id:, note_id:, body:, headers: {})
        put "#{CHANGES_V2_PATH}/#{change_id}/notes/#{note_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a note on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param note_id [Integer] ID of the note
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_change_note(change_id:, note_id:, headers: {})
        delete "#{CHANGES_V2_PATH}/#{change_id}/notes/#{note_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — TASKS
      # ════════════════════════════════════════════════════════════════

      # List tasks on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 10)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_tasks(change_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{CHANGES_V2_PATH}/#{change_id}/tasks", params: query_params, headers: headers
        parse_response_body
      end

      # Create a task on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param body [Hash] Task details (title, description, due_date, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_change_task(change_id:, body:, headers: {})
        post "#{CHANGES_V2_PATH}/#{change_id}/tasks", params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific task on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param task_id [Integer] ID of the task
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_change_task(change_id:, task_id:, headers: {})
        get "#{CHANGES_V2_PATH}/#{change_id}/tasks/#{task_id}", headers: headers
        parse_response_body
      end

      # Update a task on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param task_id [Integer] ID of the task
      # @param body [Hash] Updated task details
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_change_task(change_id:, task_id:, body:, headers: {})
        put "#{CHANGES_V2_PATH}/#{change_id}/tasks/#{task_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a task on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param task_id [Integer] ID of the task
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_change_task(change_id:, task_id:, headers: {})
        delete "#{CHANGES_V2_PATH}/#{change_id}/tasks/#{task_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — TIME ENTRIES
      # ════════════════════════════════════════════════════════════════

      # List time entries on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 10)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_time_entries(change_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{CHANGES_V2_PATH}/#{change_id}/time_entries", params: query_params, headers: headers
        parse_response_body
      end

      # Create a time entry on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param body [Hash] Time entry details (agent_id, time_spent, note, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_change_time_entry(change_id:, body:, headers: {})
        post "#{CHANGES_V2_PATH}/#{change_id}/time_entries",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific time entry on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param time_entry_id [Integer] ID of the time entry
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_change_time_entry(change_id:, time_entry_id:, headers: {})
        get "#{CHANGES_V2_PATH}/#{change_id}/time_entries/#{time_entry_id}", headers: headers
        parse_response_body
      end

      # Update a time entry on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param time_entry_id [Integer] ID of the time entry
      # @param body [Hash] Updated time entry details
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_change_time_entry(change_id:, time_entry_id:, body:, headers: {})
        put "#{CHANGES_V2_PATH}/#{change_id}/time_entries/#{time_entry_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a time entry on a change.
      #
      # @param change_id [Integer] ID of the change
      # @param time_entry_id [Integer] ID of the time entry
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_change_time_entry(change_id:, time_entry_id:, headers: {})
        delete "#{CHANGES_V2_PATH}/#{change_id}/time_entries/#{time_entry_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CONVENIENCE / FACTORY METHODS
      # ════════════════════════════════════════════════════════════════

      # Build default change attributes suitable for creation.
      # Override any key by passing keyword arguments.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] Change attributes hash
      def default_change_attrs(**overrides)
        {
          subject: "Change #{SecureRandom.hex(4)}",
          description: '<p>Auto-generated change for integration testing</p>',
          priority: 1,
          impact: 1,
          status: 1,
          risk: 1,
          change_type: 1
        }.merge(overrides)
      end

      # Create a change and return its parsed data, raising on failure.
      # Useful for setting up test prerequisites.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Change attributes (defaults are provided)
      # @return [Hash] The created change hash from the response
      # @raise [RuntimeError] If the creation request does not return 201
      def create_change!(headers:, **attrs)
        merged = default_change_attrs(**attrs)
        create_change(subject: merged.delete(:subject), headers: headers, **merged)
        parse_response_body!(expected_statuses: [201], resource_name: 'change')&.dig('change')
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — BELOW THIS LINE
      # ════════════════════════════════════════════════════════════════

      # ────────────────────────────────────────────────────────────────
      #  ASSOCIATIONS — PROBLEMS
      # ────────────────────────────────────────────────────────────────

      # Associate problems to a change.
      #
      # @param change_id [Integer] Display ID of the change
      # @param item_ids [Array<Integer>] Problem IDs to associate (max 30)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def associate_problems_to_change(change_id:, item_ids:, headers: {})
        put "#{CHANGES_PATH}/#{change_id}/problems/associate",
            params: { item_ids: item_ids }.to_json, headers: headers
        parse_response_body
      end

      # List associated problems for a change.
      #
      # @param change_id [Integer] Display ID of the change
      # @param filter [String] Filter type (e.g. 'list')
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_problems(change_id:, filter: 'list', headers: {})
        get "#{CHANGES_PATH}/#{change_id}/problems",
            params: compact_params(filter: filter), headers: headers
        parse_response_body
      end

      # Disassociate a problem from a change.
      #
      # @param change_id [Integer] Display ID of the change
      # @param problem_id [Integer] Display ID of the problem
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def disassociate_problem_from_change(change_id:, problem_id:, headers: {})
        delete "#{CHANGES_PATH}/#{change_id}/problems/#{problem_id}", headers: headers
        nil
      end

      # Search problems to associate with a change.
      #
      # @param search [String] Search query
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def search_problems_for_change(search:, headers: {})
        get "#{CHANGES_PATH}/problems/search",
            params: compact_params(search: search), headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  ASSOCIATIONS — TICKETS
      # ────────────────────────────────────────────────────────────────

      # Associate tickets to a change.
      #
      # @param change_id [Integer] Display ID of the change
      # @param item_ids [Array<Integer>] Ticket IDs to associate (max 30)
      # @param module_type [String] 'ticket' or 'ticket_cause'
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def associate_tickets_to_change(change_id:, item_ids:, _module_type: 'ticket', headers: {})
        put "#{CHANGES_PATH}/#{change_id}/tickets/associate",
            params: { item_ids: item_ids }.to_json,
            headers: headers
      end

      # List associated tickets for a change.
      #
      # @param change_id [Integer] Display ID of the change
      # @param filter [String] Filter type
      # @param module_type [String] 'change' or 'change_cause'
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_tickets(change_id:, filter: 'list', module_type: 'change', headers: {})
        get "#{CHANGES_PATH}/#{change_id}/tickets",
            params: compact_params(filter: filter, module_type: module_type), headers: headers
        parse_response_body
      end

      # Disassociate a ticket from a change.
      #
      # @param change_id [Integer] Display ID of the change
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def disassociate_ticket_from_change(change_id:, ticket_id:, headers: {})
        delete "#{CHANGES_PATH}/#{change_id}/tickets/#{ticket_id}", headers: headers
        nil
      end

      # Search tickets to associate with a change.
      #
      # @param search [String] Search query
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def search_tickets_for_change(search:, headers: {})
        get "#{CHANGES_PATH}/tickets/search",
            params: compact_params(search: search), headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  ASSOCIATIONS — RELEASES
      # ────────────────────────────────────────────────────────────────

      # Associate or disassociate a release to/from a change.
      #
      # @param change_id [Integer] Display ID of the change
      # @param release_id [Integer] Display ID of the release
      # @param operation [String] 'link' or 'unlink'
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def toggle_change_release(change_id:, release_id:, operation:, headers: {})
        put "#{CHANGES_PATH}/#{change_id}/releases/#{release_id}",
            params: { type: operation }.to_json, headers: headers
        parse_response_body
      end

      # List associated releases for a change.
      #
      # @param change_id [Integer] Display ID of the change
      # @param filter [String] Filter type (e.g. 'list')
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_releases(change_id:, filter: 'list', headers: {})
        get "#{CHANGES_PATH}/#{change_id}/releases",
            params: compact_params(filter: filter), headers: headers
        parse_response_body
      end

      # Search releases to associate with a change.
      #
      # @param search [String] Search query
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def search_releases_for_change(search:, headers: {})
        get "#{CHANGES_PATH}/releases/search",
            params: compact_params(search: search), headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  APPROVALS
      # ────────────────────────────────────────────────────────────────

      # List approvals for a change.
      #
      # @param change_id [Integer] Unique ID of the change
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_approvals(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/approvals", headers: headers
        parse_response_body
      end

      # Create an approval for a change.
      #
      # @param change_id [Integer] Unique ID of the change
      # @param approval_type [Integer] 1=Everyone, 2=Anyone, 3=Majority, 4=First Responder
      # @param notified_to [Array<Integer>] Agent IDs to notify
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_change_approval(change_id:, approval_type:, notified_to:, headers: {})
        post "#{CHANGES_PATH}/#{change_id}/approvals",
             params: { approval_type: approval_type, notified_to: notified_to }.to_json,
             headers: headers
        parse_response_body
      end

      # Cancel an approval for a change.
      #
      # @param change_id [Integer] Unique ID of the change
      # @param approval_id [Integer] Unique ID of the approval
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def cancel_change_approval(change_id:, approval_id:, headers: {})
        put "#{CHANGES_PATH}/#{change_id}/approvals/#{approval_id}/cancel",
            params: {}.to_json, headers: headers
        parse_response_body
      end

      # Resend/remind an approval for a change.
      #
      # @param change_id [Integer] Unique ID of the change
      # @param approval_id [Integer] Unique ID of the approval
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def resend_change_approval(change_id:, approval_id:, headers: {})
        put "#{CHANGES_PATH}/#{change_id}/approvals/#{approval_id}/resend",
            params: {}.to_json, headers: headers
        parse_response_body
      end

      # Fetch approval content for a specific approval item.
      #
      # @param change_id [Integer] Unique ID of the change
      # @param approval_id [Integer] Unique ID of the approval
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_change_approval_content(change_id:, approval_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/approvals/#{approval_id}/approval-content",
            headers: headers
        parse_response_body
      end

      # Query approval details for a change.
      #
      # @param change_id [Integer] Unique ID of the change
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def query_change_approval(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/approvals/query-approval", headers: headers
        parse_response_body
      end

      # List CAB members for a change.
      #
      # @param change_id [Integer] Unique ID of the change
      # @param cab_id [String] CAB group ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_cab_members(change_id:, cab_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/cab-members",
            params: compact_params(cab_id: cab_id), headers: headers
        parse_response_body
      end

      # List service owners for a change (impacted services).
      #
      # @param change_id [Integer] Unique ID of the change
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_service_owners(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/service-owners", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  PLANNING FIELDS
      # ────────────────────────────────────────────────────────────────

      # List planning fields for a change.
      #
      # @param change_id [Integer] Change ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_planning_fields(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/planning-fields", headers: headers
        parse_response_body
      end

      # Create a planning field for a change.
      #
      # @param change_id [Integer] Change ID
      # @param field_type [String] One of: change_reason, change_impact, change_plan, backout_plan
      # @param body [Hash] Planning field body
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_change_planning_field(change_id:, field_type:, body:, headers: {})
        post "#{CHANGES_PATH}/#{change_id}/planning-fields?id=#{field_type}",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # Update a planning field for a change.
      #
      # @param change_id [Integer] Change ID
      # @param field_id [String] Planning field type identifier
      # @param body [Hash] Planning field body
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_change_planning_field(change_id:, field_id:, body:, headers: {})
        put "#{CHANGES_PATH}/#{change_id}/planning-fields/#{field_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a planning field for a change.
      #
      # @param change_id [Integer] Change ID
      # @param field_id [String] Planning field type identifier
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_change_planning_field(change_id:, field_id:, headers: {})
        delete "#{CHANGES_PATH}/#{change_id}/planning-fields/#{field_id}", headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  REVIEWS
      # ────────────────────────────────────────────────────────────────

      # Fetch change review info.
      #
      # @param change_id [Integer] Change ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_change_review(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/review", headers: headers
        parse_response_body
      end

      # Create a change review.
      #
      # @param change_id [Integer] Change ID
      # @param body [Hash] Review body
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_change_review(change_id:, body:, headers: {})
        post "#{CHANGES_PATH}/#{change_id}/review",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # Update a change review.
      #
      # @param change_id [Integer] Change ID
      # @param review_id [Integer] Review ID
      # @param body [Hash] Review body
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_change_review(change_id:, review_id:, body:, headers: {})
        put "#{CHANGES_PATH}/#{change_id}/review/#{review_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a change review.
      #
      # @param change_id [Integer] Change ID
      # @param review_id [Integer] Review ID
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_change_review(change_id:, review_id:, headers: {})
        delete "#{CHANGES_PATH}/#{change_id}/review/#{review_id}", headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  TASKS
      # ────────────────────────────────────────────────────────────────

      # Update task dependency for a change.
      #
      # @param change_id [Integer] Change ID
      # @param dependency_type [Integer] 0=none, 1=sequential
      # @param retain_completed_tasks [Boolean, nil] Whether to retain completed tasks
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_change_task_dependency(change_id:, dependency_type:, retain_completed_tasks: nil, headers: {})
        body = compact_params(dependency_type: dependency_type, retain_completed_tasks: retain_completed_tasks)
        put "#{CHANGES_PATH}/#{change_id}/tasks/update-dependency",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Update task sequencing / reordering for a change.
      #
      # @param change_id [Integer] Change ID
      # @param body [Hash] Task reordering payload
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_change_task_sequencing(change_id:, body:, headers: {})
        put "#{CHANGES_PATH}/#{change_id}/tasks/update",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  WATCHERS
      # ────────────────────────────────────────────────────────────────

      # List watchers for a change.
      #
      # @param change_id [Integer] Display ID of the change
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_watchers(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/watchers", headers: headers
        parse_response_body
      end

      # Add a watcher to a change.
      #
      # @param change_id [Integer] Display ID of the change
      # @param user_id [Integer] User ID to add as watcher
      # @param headers [Hash] HTTP headers
      # @return [nil] 204 No Content on success
      def add_change_watcher(change_id:, user_id:, headers: {})
        post "#{CHANGES_PATH}/#{change_id}/watchers",
             params: { user_id: user_id }.to_json, headers: headers
        nil
      end

      # Unwatch a change (remove self or a user as watcher).
      #
      # @param change_id [Integer] Display ID of the change
      # @param user_id [Integer] User ID to remove
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def unwatch_change(change_id:, user_id:, headers: {})
        delete "#{CHANGES_PATH}/#{change_id}/unwatch",
               params: compact_params(user_id: user_id), headers: headers
        nil
      end

      # Unwatch multiple changes at once.
      #
      # @param ids [Array<Integer>] Change IDs to unwatch
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def unwatch_multiple_changes(ids:, headers: {})
        put "#{CHANGES_PATH}/unwatch-multiple",
            params: { ids: ids }.to_json, headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  ASSETS
      # ────────────────────────────────────────────────────────────────

      # List assets associated with a change.
      #
      # @param change_id [Integer] Change display ID
      # @param filter [String, nil] Optional filter (e.g. 'impacted_services')
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_assets(change_id:, filter: nil, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/assets",
            params: compact_params(filter: filter), headers: headers
        parse_response_body
      end

      # Associate assets to a change.
      #
      # @param change_id [Integer] Change display ID
      # @param item_ids [Array<Integer>] Asset display IDs
      # @param cmdb_request_type [Integer, nil] Request type for impacted services flow
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def associate_assets_to_change(change_id:, item_ids:, cmdb_request_type: nil, headers: {})
        body = compact_params(item_ids: item_ids, cmdb_request_type: cmdb_request_type)
        put "#{CHANGES_PATH}/#{change_id}/assets/associate",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Detach assets from a change.
      #
      # @param change_id [Integer] Change display ID
      # @param cmdb_request_id [Integer] CMDB request ID
      # @param cmdb_request_type [Integer, nil] Request type for impacted services flow
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def detach_assets_from_change(change_id:, cmdb_request_id:, cmdb_request_type: nil, headers: {})
        body = compact_params(cmdb_request_id: cmdb_request_id, cmdb_request_type: cmdb_request_type)
        put "#{CHANGES_PATH}/#{change_id}/assets/detach",
            params: body.to_json, headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  ACTIVITIES
      # ────────────────────────────────────────────────────────────────

      # List activities for a change.
      #
      # @param change_id [Integer] Change ID
      # @param start_token [String, nil] Pagination token
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_activities(change_id:, start_token: nil, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/activities",
            params: compact_params(start_token: start_token), headers: headers
        parse_response_body
      end

      # Export activities for a change.
      #
      # @param change_id [Integer] Change ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed response (202 Accepted)
      def export_change_activities(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/export-activities", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  COLLISION DETECTION
      # ────────────────────────────────────────────────────────────────

      # Detect asset collision for a change.
      #
      # @param planned_start_date [String] ISO 8601 datetime
      # @param planned_end_date [String] ISO 8601 datetime
      # @param item_ids [String, nil] Comma-separated asset display IDs (from new page)
      # @param change_id [Integer, nil] Change display ID (from details page)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def detect_change_collision(planned_start_date:, planned_end_date:, item_ids: nil, change_id: nil, headers: {})
        params = compact_params(
          planned_start_date: planned_start_date,
          planned_end_date: planned_end_date,
          item_ids: item_ids,
          change_id: change_id
        )
        get "#{CHANGES_PATH}/detect-collision", params: params, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  TABS
      # ────────────────────────────────────────────────────────────────

      # Fetch change tab counts.
      #
      # @param change_id [Integer] Change display ID
      # @param headers [Hash] HTTP headers
      # @return [Array, nil] Parsed JSON response body
      def get_change_tabs(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/tabs", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  SEARCH
      # ────────────────────────────────────────────────────────────────

      # Search changes.
      #
      # @param search [String] Search query
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def search_changes(search:, headers: {})
        get "#{CHANGES_PATH}/search", params: compact_params(search: search), headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  TEMPLATES
      # ────────────────────────────────────────────────────────────────

      # List change templates.
      #
      # @param template_ids [String, nil] Comma-separated recent template IDs
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_templates(template_ids: nil, headers: {})
        get CHANGE_TEMPLATES_PATH,
            params: compact_params(template_ids: template_ids), headers: headers
        parse_response_body
      end

      # Search change templates.
      #
      # @param search [String] Search query
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def search_change_templates(search:, headers: {})
        get "#{CHANGE_TEMPLATES_PATH}/search",
            params: compact_params(search: search), headers: headers
        parse_response_body
      end

      # Get a specific change template by ID.
      #
      # @param template_id [Integer] Template ID
      # @param include_fields [String, nil] Additional fields (e.g. 'planning_fields')
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_change_template(template_id:, include_fields: nil, headers: {})
        get "#{CHANGE_TEMPLATES_PATH}/#{template_id}",
            params: compact_params(include: include_fields), headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  LIFECYCLE
      # ────────────────────────────────────────────────────────────────

      # Fetch change management matching lifecycle info.
      #
      # @param workspace_id [Integer] Workspace ID
      # @param change_type [Integer] Change type
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_change_lifecycle_info(workspace_id:, change_type:, headers: {})
        get "/api/_/ws/#{workspace_id}/change-management/matching-lifecycle-info",
            params: compact_params(change_type: change_type), headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  HEADERS (Personalised Column View)
      # ────────────────────────────────────────────────────────────────

      # List change headers for personalised column view.
      #
      # @param workspace_id [Integer, nil] Workspace ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_headers(workspace_id: nil, headers: {})
        get "#{CHANGES_PATH}/headers",
            params: compact_params(workspace_id: workspace_id), headers: headers
        parse_response_body
      end

      # Update change headers for personalised column view.
      #
      # @param body [Hash] Headers configuration (workspace_id, frozen_columns, columns)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_change_headers(body:, headers: {})
        post "#{CHANGES_PATH}/headers", params: body.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  EXPORT
      # ────────────────────────────────────────────────────────────────

      # Export changes.
      #
      # @param body [Hash] Export request body
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def export_changes(body:, headers: {})
        post "#{CHANGES_PATH}/export", params: body.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  BULK OPERATIONS
      # ────────────────────────────────────────────────────────────────

      # Delete multiple changes (soft delete).
      #
      # @param ids [String] Comma-separated change display IDs
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_multiple_changes(ids:, headers: {})
        delete "#{CHANGES_PATH}/delete-multiple",
               params: compact_params(ids: ids), headers: headers
        nil
      end

      # Permanently delete changes.
      #
      # @param ids [String] Comma-separated change display IDs
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_changes_forever(ids:, headers: {})
        delete "#{CHANGES_PATH}/delete-forever",
               params: compact_params(ids: ids), headers: headers
        nil
      end

      # Empty change trash.
      #
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def empty_change_trash(headers: {})
        delete "#{CHANGES_PATH}/empty-trash", headers: headers
        nil
      end

      # Pick up changes (assign to self).
      #
      # @param ids [Array<Integer>] Change IDs
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def pick_up_changes(ids:, headers: {})
        put "#{CHANGES_PATH}/pick-up", params: { ids: ids }.to_json, headers: headers
        nil
      end

      # Assign multiple changes.
      #
      # @param ids [Array<Integer>] Change IDs
      # @param owner_id [Integer] Agent ID to assign
      # @param group_id [Integer, nil] Group ID
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def assign_multiple_changes(ids:, owner_id:, group_id: nil, headers: {})
        body = compact_params(ids: ids, owner_id: owner_id, group_id: group_id)
        put "#{CHANGES_PATH}/assign-multiple", params: body.to_json, headers: headers
        nil
      end

      # Restore multiple deleted changes.
      #
      # @param ids [Array<Integer>] Change IDs
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def restore_multiple_changes(ids:, headers: {})
        put "#{CHANGES_PATH}/restore-multiple", params: { ids: ids }.to_json, headers: headers
        nil
      end

      # Move changes to another workspace.
      #
      # @param ids [Array<Integer>] Change IDs
      # @param workspace_id [Integer] Target workspace ID
      # @param owner_id [Integer, nil] New owner ID
      # @param group_id [Integer, nil] New group ID
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def move_changes_to_workspace(ids:, workspace_id:, owner_id: nil, group_id: nil, headers: {})
        body = compact_params(ids: ids, workspace_id: workspace_id, owner_id: owner_id, group_id: group_id)
        put "#{CHANGES_PATH}/move-workspace", params: body.to_json, headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  QUICK ACTION
      # ────────────────────────────────────────────────────────────────

      # Perform a quick action on a change (assign status/priority/group/agent).
      #
      # @param id [Integer] Change ID
      # @param assign [String] What to assign (e.g. 'status', 'priority', 'group', 'agent')
      # @param value [Integer] Value to set
      # @param sub_value [Integer, nil] Sub-value (e.g. agent ID when assigning group)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def change_quick_action(id:, assign:, value:, sub_value: nil, headers: {})
        body = compact_params(id: id, assign: assign, value: value, sub_value: sub_value)
        put "#{CHANGES_PATH}/quick-action", params: body.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  ADJACENT ITEMS
      # ────────────────────────────────────────────────────────────────

      # Get adjacent change items (previous/next).
      #
      # @param change_id [Integer] Change display ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON with previous_item / next_item
      def get_adjacent_changes(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/adjacent-items", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  IMPACTED SERVICES
      # ────────────────────────────────────────────────────────────────

      # Refresh impacted services for a change.
      #
      # @param change_id [Integer] Change ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed response (202 Accepted)
      def refresh_change_impacted_services(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/refresh-impacted-services", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  RISK ANALYSIS
      # ────────────────────────────────────────────────────────────────

      # Fetch risk analysis data for a change.
      #
      # @param change_id [Integer] Change display ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_change_risk_analysis(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/risk-analysis", headers: headers
        parse_response_body
      end

      # Trigger a manual risk analysis refresh for a change.
      #
      # @param change_id [Integer] Change display ID
      # @param headers [Hash] HTTP headers
      # @return [nil] 202 Accepted
      def refresh_change_risk_analysis(change_id:, headers: {})
        put "#{CHANGES_PATH}/#{change_id}/refresh-risk-analysis", headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  DEVOPS — PULL REQUESTS
      # ────────────────────────────────────────────────────────────────

      # List pull requests associated with a change.
      #
      # @param change_id [Integer] Change ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_pull_requests(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/pull-requests", headers: headers
        parse_response_body
      end

      # Associate pull requests to a change.
      #
      # @param change_id [Integer] Change ID
      # @param body [Hash] Pull request association payload
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def associate_pull_requests_to_change(change_id:, body:, headers: {})
        post "#{CHANGES_PATH}/#{change_id}/pull-requests/associate",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # Disassociate pull requests from a change.
      #
      # @param change_id [Integer] Change ID
      # @param body [Hash] Pull request disassociation payload
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def disassociate_pull_requests_from_change(change_id:, body:, headers: {})
        post "#{CHANGES_PATH}/#{change_id}/pull-requests/disassociate",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  DEVOPS — WORK ITEMS
      # ────────────────────────────────────────────────────────────────

      # List work items associated with a change.
      #
      # @param change_id [Integer] Change ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_work_items(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/work-items", headers: headers
        parse_response_body
      end

      # Associate work items to a change.
      #
      # @param change_id [Integer] Change ID
      # @param body [Hash] Work items association payload
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def associate_work_items_to_change(change_id:, body:, headers: {})
        post "#{CHANGES_PATH}/#{change_id}/work-items/associate",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # Disassociate work items from a change.
      #
      # @param change_id [Integer] Change ID
      # @param body [Hash] Work items disassociation payload
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def disassociate_work_items_from_change(change_id:, body:, headers: {})
        post "#{CHANGES_PATH}/#{change_id}/work-items/disassociate",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # Get associated URLs for work items on a change.
      #
      # @param change_id [Integer] Change ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_change_work_item_urls(change_id:, headers: {})
        get "#{CHANGES_PATH}/#{change_id}/work-items/associated-urls", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  TIME ENTRIES
      # ────────────────────────────────────────────────────────────────

      # Toggle timer for a change time entry.
      #
      # @param change_id [Integer] Change ID
      # @param time_entry_id [Integer] Time entry ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def toggle_change_time_entry_timer(change_id:, time_entry_id:, headers: {})
        put "#{CHANGES_PATH}/#{change_id}/time_entries/#{time_entry_id}/toggle-timer",
            params: {}.to_json, headers: headers
        parse_response_body
      end
    end
  end
end
