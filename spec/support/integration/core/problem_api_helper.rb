# frozen_string_literal: true

require_relative '../base_api_helper'

# Problem API Helper
#
# Provides helper methods for problem management API operations used in
# request specs (type: :request). Combines both the public v2 API for
# core CRUD and the private API for extended functionality.
#
# Public API Base Path:  /api/v2/problems
# Private API Base Path: /api/_/problems
#
# Endpoint categories covered:
#
#   ── Public API (v2) ──
#   Core CRUD          - create, list, get, update, delete problems
#   Restore            - restore a deleted problem
#   Move Workspace     - move problem to another workspace
#   Form Fields        - list problem form fields
#   Notes              - list, create, get, update, delete notes on a problem
#   Tasks (v2)         - list, create, get, update, delete tasks on a problem
#   Time Entries (v2)  - list, create, get, update, delete time entries on a problem
#
#   ── Private API (_) ──
#   Search             - search problems
#   Planning Fields    - list, create, update, delete
#   Solutions          - list, link/unlink, search solution articles
#   Watchers           - list, add, unwatch
#   Assets             - list, associate, detach
#   CI Associations    - associate configuration items
#   Activities         - list, export
#   Tickets            - list, associate, disassociate, search
#   Changes            - list, associate, disassociate
#   Tasks (private)    - update dependency, update sequencing
#   Time Entry Toggle  - toggle timer on/off
#   Tabs               - fetch tab counts
#   Headers            - list, update personalised columns
#   Export             - export problems
#   Quick Action       - list quick actions
#   Adjacent Items     - get adjacent problem items
#   Bulk Operations    - delete-multiple, delete-forever, empty-trash, pick-up,
#                        assign-multiple, restore-multiple, move-workspace,
#                        unwatch-multiple
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Problems API', type: :request do
#     include Integration::Core::ProblemApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists problems' do
#       list_problems(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Core
    module ProblemApiHelper
      include Integration::BaseApiHelper

      PROBLEMS_V2_PATH = '/api/v2/problems'
      PROBLEMS_PATH    = '/api/_/problems'

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CORE CRUD
      # ════════════════════════════════════════════════════════════════

      # ────────────────────────────────────────────────────────────────
      #  PROBLEMS — CREATE
      # ────────────────────────────────────────────────────────────────

      # Create a new problem.
      #
      # @param subject [String] Subject of the problem
      # @param description [String, nil] HTML description
      # @param requester_id [Integer, nil] Initiator of the problem
      # @param agent_id [Integer, nil] Assigned agent
      # @param group_id [Integer, nil] Assigned agent group
      # @param priority [Integer, nil] 1=Low, 2=Medium, 3=High, 4=Urgent
      # @param impact [Integer, nil] 1=Low, 2=Medium, 3=High
      # @param status [Integer, nil] 1=Open, 2=Change Requested, 3=Closed
      # @param due_by [String, nil] ISO 8601 datetime
      # @param department_id [Integer, nil] Department
      # @param category [String, nil] Category
      # @param sub_category [String, nil] Sub-category
      # @param item_category [String, nil] Item category
      # @param known_error [Boolean, nil] Whether this is a known error
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters
      # @return [Hash, nil] Parsed JSON response body
      def create_problem(subject:, description: nil, requester_id: nil, agent_id: nil,
                         group_id: nil, priority: nil, impact: nil, status: nil,
                         due_by: nil, department_id: nil, category: nil,
                         sub_category: nil, item_category: nil, known_error: nil,
                         headers: {}, **extra_params)
        params = compact_params(
          subject: subject, description: description, requester_id: requester_id,
          agent_id: agent_id, group_id: group_id, priority: priority, impact: impact,
          status: status, due_by: due_by, department_id: department_id,
          category: category, sub_category: sub_category, item_category: item_category,
          known_error: known_error
        ).merge(extra_params)

        post PROBLEMS_V2_PATH, params: params.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  PROBLEMS — LIST
      # ────────────────────────────────────────────────────────────────

      # List all problems with optional pagination and filters.
      #
      # @param updated_since [String, nil] ISO 8601 datetime filter
      # @param page [Integer, nil] Page number (default: 1)
      # @param per_page [Integer, nil] Results per page (default: 30)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_problems(updated_since: nil, page: nil, per_page: nil, headers: {})
        query_params = compact_params(
          updated_since: updated_since, page: page, per_page: per_page
        )

        get PROBLEMS_V2_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  PROBLEMS — VIEW
      # ────────────────────────────────────────────────────────────────

      # Retrieve a single problem by ID.
      #
      # @param problem_id [Integer] ID of the problem
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_problem(problem_id:, headers: {})
        get "#{PROBLEMS_V2_PATH}/#{problem_id}", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  PROBLEMS — UPDATE
      # ────────────────────────────────────────────────────────────────

      # Update an existing problem.
      #
      # @param problem_id [Integer] ID of the problem to update
      # @param attrs [Hash] Problem attributes to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_problem(problem_id:, headers: {}, **attrs)
        put "#{PROBLEMS_V2_PATH}/#{problem_id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  PROBLEMS — DELETE
      # ────────────────────────────────────────────────────────────────

      # Delete a problem by ID.
      #
      # @param problem_id [Integer] ID of the problem to delete
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_problem(problem_id:, headers: {})
        delete "#{PROBLEMS_V2_PATH}/#{problem_id}", headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  PROBLEMS — RESTORE
      # ────────────────────────────────────────────────────────────────

      # Restore a previously deleted problem.
      #
      # @param problem_id [Integer] ID of the problem to restore
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def restore_problem(problem_id:, headers: {})
        post "#{PROBLEMS_V2_PATH}/#{problem_id}/restore", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  PROBLEMS — MOVE WORKSPACE
      # ────────────────────────────────────────────────────────────────

      # Move a problem to a different workspace.
      #
      # @param problem_id [Integer] ID of the problem
      # @param workspace_id [Integer] Target workspace ID
      # @param group_id [Integer, nil] New assigned group
      # @param agent_id [Integer, nil] New assigned agent
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters
      # @return [Hash, nil] Parsed JSON response body
      def move_problem_workspace(problem_id:, workspace_id:, group_id: nil,
                                 agent_id: nil, headers: {}, **extra_params)
        params = compact_params(
          workspace_id: workspace_id, group_id: group_id, agent_id: agent_id
        ).merge(extra_params)

        put "#{PROBLEMS_V2_PATH}/#{problem_id}/move_workspace",
            params: params.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  PROBLEMS — FORM FIELDS
      # ────────────────────────────────────────────────────────────────

      # List all problem form fields.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_form_fields(headers: {})
        get '/api/v2/problem_form_fields', headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — NOTES
      # ════════════════════════════════════════════════════════════════

      # List notes on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 30)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_notes(problem_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{PROBLEMS_V2_PATH}/#{problem_id}/notes", params: query_params, headers: headers
        parse_response_body
      end

      # Create a note on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param body [Hash] Note content (body, body_html, notify_emails, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_problem_note(problem_id:, body:, headers: {})
        post "#{PROBLEMS_V2_PATH}/#{problem_id}/notes", params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific note on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param note_id [Integer] ID of the note
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_problem_note(problem_id:, note_id:, headers: {})
        get "#{PROBLEMS_V2_PATH}/#{problem_id}/notes/#{note_id}", headers: headers
        parse_response_body
      end

      # Update a note on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param note_id [Integer] ID of the note
      # @param body [Hash] Updated note content
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_problem_note(problem_id:, note_id:, body:, headers: {})
        put "#{PROBLEMS_V2_PATH}/#{problem_id}/notes/#{note_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a note on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param note_id [Integer] ID of the note
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_problem_note(problem_id:, note_id:, headers: {})
        delete "#{PROBLEMS_V2_PATH}/#{problem_id}/notes/#{note_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — TASKS
      # ════════════════════════════════════════════════════════════════

      # List tasks on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 10)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_tasks(problem_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{PROBLEMS_V2_PATH}/#{problem_id}/tasks", params: query_params, headers: headers
        parse_response_body
      end

      # Create a task on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param body [Hash] Task details (title, description, due_date, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_problem_task(problem_id:, body:, headers: {})
        post "#{PROBLEMS_V2_PATH}/#{problem_id}/tasks", params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific task on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param task_id [Integer] ID of the task
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_problem_task(problem_id:, task_id:, headers: {})
        get "#{PROBLEMS_V2_PATH}/#{problem_id}/tasks/#{task_id}", headers: headers
        parse_response_body
      end

      # Update a task on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param task_id [Integer] ID of the task
      # @param body [Hash] Updated task details
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_problem_task(problem_id:, task_id:, body:, headers: {})
        put "#{PROBLEMS_V2_PATH}/#{problem_id}/tasks/#{task_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a task on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param task_id [Integer] ID of the task
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_problem_task(problem_id:, task_id:, headers: {})
        delete "#{PROBLEMS_V2_PATH}/#{problem_id}/tasks/#{task_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — TIME ENTRIES
      # ════════════════════════════════════════════════════════════════

      # List time entries on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 10)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_time_entries(problem_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{PROBLEMS_V2_PATH}/#{problem_id}/time_entries", params: query_params, headers: headers
        parse_response_body
      end

      # Create a time entry on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param body [Hash] Time entry details (agent_id, time_spent, note, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_problem_time_entry(problem_id:, body:, headers: {})
        post "#{PROBLEMS_V2_PATH}/#{problem_id}/time_entries", params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific time entry on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param time_entry_id [Integer] ID of the time entry
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_problem_time_entry(problem_id:, time_entry_id:, headers: {})
        get "#{PROBLEMS_V2_PATH}/#{problem_id}/time_entries/#{time_entry_id}", headers: headers
        parse_response_body
      end

      # Update a time entry on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param time_entry_id [Integer] ID of the time entry
      # @param body [Hash] Updated time entry details
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_problem_time_entry(problem_id:, time_entry_id:, body:, headers: {})
        put "#{PROBLEMS_V2_PATH}/#{problem_id}/time_entries/#{time_entry_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a time entry on a problem.
      #
      # @param problem_id [Integer] ID of the problem
      # @param time_entry_id [Integer] ID of the time entry
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_problem_time_entry(problem_id:, time_entry_id:, headers: {})
        delete "#{PROBLEMS_V2_PATH}/#{problem_id}/time_entries/#{time_entry_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CONVENIENCE / FACTORY METHODS
      # ════════════════════════════════════════════════════════════════

      # Build default problem attributes suitable for creation.
      # Override any key by passing keyword arguments.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] Problem attributes hash
      def default_problem_attrs(**overrides)
        {
          subject: "Problem #{SecureRandom.hex(4)}",
          description: 'Auto-generated problem for integration testing',
          priority: 1,
          status: 1,
          impact: 1
        }.merge(overrides)
      end

      # Create a problem and return its parsed data, raising on failure.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Problem attributes (defaults are provided)
      # @return [Hash] The created problem hash from the response
      # @raise [RuntimeError] If the creation request does not return 201
      def create_problem!(headers:, **attrs)
        merged = default_problem_attrs(**attrs)
        create_problem(subject: merged.delete(:subject), headers: headers, **merged)
        parse_response_body!(expected_statuses: [201], resource_name: 'problem')&.dig('problem')
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — SEARCH
      # ════════════════════════════════════════════════════════════════

      # Search problems by keyword.
      #
      # @param search [String] Search query string
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def search_problems(search:, headers: {})
        get "#{PROBLEMS_PATH}/search", params: { search: search }, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — PLANNING FIELDS
      # ════════════════════════════════════════════════════════════════

      # List planning fields for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_planning_fields(problem_id:, headers: {})
        get "#{PROBLEMS_PATH}/#{problem_id}/planning-fields", headers: headers
        parse_response_body
      end

      # Create a planning field for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param field_type [String] Planning field type: problem_cause, problem_impact, or problem_symptom
      # @param body [Hash] Planning field content
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_problem_planning_field(problem_id:, _field_type:, body:, headers: {})
        post "#{PROBLEMS_PATH}/#{problem_id}/planning-fields",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # Update a planning field for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param field_type [String] Planning field type: problem_cause, problem_impact, or problem_symptom
      # @param body [Hash] Updated planning field content
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_problem_planning_field(problem_id:, field_type:, body:, headers: {})
        put "#{PROBLEMS_PATH}/#{problem_id}/planning-fields/#{field_type}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a planning field for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param field_type [String] Planning field type: problem_cause, problem_impact, or problem_symptom
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_problem_planning_field(problem_id:, field_type:, headers: {})
        delete "#{PROBLEMS_PATH}/#{problem_id}/planning-fields/#{field_type}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — SOLUTIONS
      # ════════════════════════════════════════════════════════════════

      # List attached solution articles for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_solutions(problem_id:, headers: {})
        get "#{PROBLEMS_PATH}/#{problem_id}/solutions", headers: headers
        parse_response_body
      end

      # Link or unlink a solution article to/from a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param solution_id [Integer] ID of the solution article
      # @param type [String] Operation type: 'link' or 'unlink'
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def toggle_problem_solution(problem_id:, solution_id:, type:, headers: {})
        put "#{PROBLEMS_PATH}/#{problem_id}/solutions/#{solution_id}",
            params: { type: type }.to_json, headers: headers
        parse_response_body
      end

      # Search solution articles for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param article_type [String] Solution article type ('1' or '2')
      # @param search_key [String, nil] Search term (min 2 chars)
      # @param workspace_id [Integer, nil] Workspace of the problem
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def search_problem_solutions(problem_id:, article_type:, search_key: nil,
                                   workspace_id: nil, headers: {})
        query_params = compact_params(
          article_type: article_type, search_key: search_key, workspace_id: workspace_id
        )
        get "#{PROBLEMS_PATH}/#{problem_id}/solutions/search",
            params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — WATCHERS
      # ════════════════════════════════════════════════════════════════

      # List all watchers of a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body with watcher_ids array
      def list_problem_watchers(problem_id:, headers: {})
        get "#{PROBLEMS_PATH}/#{problem_id}/watchers", headers: headers
        parse_response_body
      end

      # Add a watcher to a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param user_id [Integer] User ID of the agent to add as watcher
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def add_problem_watcher(problem_id:, user_id:, headers: {})
        post "#{PROBLEMS_PATH}/#{problem_id}/watchers",
             params: { user_id: user_id }.to_json, headers: headers
        nil
      end

      # Unwatch (unsubscribe) an agent from a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param user_id [Integer] User ID of the watcher to remove
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def unwatch_problem(problem_id:, user_id:, headers: {})
        delete "#{PROBLEMS_PATH}/#{problem_id}/unwatch",
               params: { user_id: user_id }, headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — ASSETS
      # ════════════════════════════════════════════════════════════════

      # List associated assets for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_assets(problem_id:, headers: {})
        get "#{PROBLEMS_PATH}/#{problem_id}/assets", headers: headers
        parse_response_body
      end

      # Associate assets to a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param item_ids [Array<Integer>] Asset display IDs to associate
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def associate_problem_assets(problem_id:, item_ids:, headers: {})
        put "#{PROBLEMS_PATH}/#{problem_id}/assets/associate",
            params: { item_ids: item_ids }.to_json, headers: headers
        parse_response_body
      end

      # Detach an asset from a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param cmdb_request_id [Integer] CMDB request ID of the association to detach
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def detach_problem_asset(problem_id:, cmdb_request_id:, headers: {})
        put "#{PROBLEMS_PATH}/#{problem_id}/assets/detach",
            params: { cmdb_request_id: cmdb_request_id }.to_json, headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — CI ASSOCIATIONS
      # ════════════════════════════════════════════════════════════════

      # Associate configuration items to a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param body [Hash] CI association payload
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def associate_problem_ci(problem_id:, body:, headers: {})
        put "#{PROBLEMS_PATH}/#{problem_id}/associate-ci",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — ACTIVITIES
      # ════════════════════════════════════════════════════════════════

      # List activities for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param start_token [String, nil] Pagination token
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_activities(problem_id:, start_token: nil, headers: {})
        query_params = compact_params(start_token: start_token)
        get "#{PROBLEMS_PATH}/#{problem_id}/activities", params: query_params, headers: headers
        parse_response_body
      end

      # Export activities for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def export_problem_activities(problem_id:, headers: {})
        get "#{PROBLEMS_PATH}/#{problem_id}/export-activities", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — TICKETS ASSOCIATION
      # ════════════════════════════════════════════════════════════════

      # List associated tickets for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param filter [String] Filter type: 'associated' or 'archived'
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_tickets(problem_id:, filter: 'associated', headers: {})
        get "#{PROBLEMS_PATH}/#{problem_id}/tickets",
            params: { filter: filter }, headers: headers
        parse_response_body
      end

      # Associate tickets to a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param item_ids [Array<Integer>] Ticket display IDs to associate (max 30)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def associate_problem_tickets(problem_id:, item_ids:, headers: {})
        put "#{PROBLEMS_PATH}/#{problem_id}/tickets/associate",
            params: { item_ids: item_ids }.to_json, headers: headers
        parse_response_body
      end

      # Disassociate a ticket from a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param ticket_id [Integer] Display ID of the ticket to disassociate
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def disassociate_problem_ticket(problem_id:, ticket_id:, headers: {})
        delete "#{PROBLEMS_PATH}/#{problem_id}/tickets/#{ticket_id}", headers: headers
        nil
      end

      # Search tickets for association with a problem.
      #
      # @param search [String] Search query
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def search_problem_tickets(search:, headers: {})
        get "#{PROBLEMS_PATH}/tickets/search", params: { search: search }, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — CHANGES ASSOCIATION
      # ════════════════════════════════════════════════════════════════

      # List associated changes for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param filter [String] Filter type (default: 'associated')
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_changes(problem_id:, filter: 'associated', headers: {})
        get "#{PROBLEMS_PATH}/#{problem_id}/changes",
            params: { filter: filter }, headers: headers
        parse_response_body
      end

      # Associate changes to a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param item_ids [Array<Integer>] Change display IDs to associate
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def associate_problem_changes(problem_id:, item_ids:, headers: {})
        put "#{PROBLEMS_PATH}/#{problem_id}/changes/associate",
            params: { item_ids: item_ids }.to_json, headers: headers
        parse_response_body
      end

      # Disassociate a change from a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param change_id [Integer] Display ID of the change to disassociate
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def disassociate_problem_change(problem_id:, change_id:, headers: {})
        delete "#{PROBLEMS_PATH}/#{problem_id}/changes/#{change_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — TASKS (EXTENDED)
      # ════════════════════════════════════════════════════════════════

      # Update task dependency type for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param dependency_type [Integer] Dependency type (0 or 1)
      # @param retain_completed_tasks [Boolean, nil] Whether to retain completed tasks
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_problem_task_dependency(problem_id:, dependency_type:,
                                         retain_completed_tasks: nil, headers: {})
        params = compact_params(
          dependency_type: dependency_type,
          retain_completed_tasks: retain_completed_tasks
        )
        put "#{PROBLEMS_PATH}/#{problem_id}/tasks/update-dependency",
            params: params.to_json, headers: headers
        parse_response_body
      end

      # Update task sequencing/reorder for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param body [Hash] Task sequencing payload (id, action, stack_rank, predecessor, successor, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_problem_task_sequence(problem_id:, body:, headers: {})
        put "#{PROBLEMS_PATH}/#{problem_id}/tasks/update",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — TIME ENTRY TOGGLE
      # ════════════════════════════════════════════════════════════════

      # Toggle timer on/off for a time entry on a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param time_entry_id [Integer] ID of the time entry
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def toggle_problem_timer(problem_id:, time_entry_id:, headers: {})
        put "#{PROBLEMS_PATH}/#{problem_id}/time_entries/#{time_entry_id}/toggle-timer",
            headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — TABS
      # ════════════════════════════════════════════════════════════════

      # Fetch tab counts for a problem.
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_problem_tabs(problem_id:, headers: {})
        get "#{PROBLEMS_PATH}/#{problem_id}/tabs", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — HEADERS
      # ════════════════════════════════════════════════════════════════

      # List problem headers for personalised column view.
      #
      # @param workspace_id [Integer, nil] Workspace ID
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_problem_headers(workspace_id: nil, headers: {})
        query_params = compact_params(workspace_id: workspace_id)
        get "#{PROBLEMS_PATH}/headers", params: query_params, headers: headers
        parse_response_body
      end

      # Update problem headers for personalised column view.
      #
      # @param body [Hash] Header configuration (workspace_id, frozen_columns, columns)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_problem_headers(body:, headers: {})
        post "#{PROBLEMS_PATH}/headers", params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — EXPORT
      # ════════════════════════════════════════════════════════════════

      # Export problems.
      #
      # @param body [Hash] Export request payload
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def export_problems(body:, headers: {})
        post "#{PROBLEMS_PATH}/export", params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — QUICK ACTION
      # ════════════════════════════════════════════════════════════════

      # Perform a quick action on a problem (assign status/priority/group/agent).
      #
      # @param id [Integer] Problem ID
      # @param assign [String] What to assign: 'status', 'priority', 'group', 'agent'
      # @param value [Integer] ID of the target (group/status/priority ID)
      # @param sub_value [Integer, nil] ID of the agent (when assigning group+agent)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def problem_quick_action(id:, assign:, value:, sub_value: nil, headers: {})
        params = compact_params(id: id, assign: assign, value: value, sub_value: sub_value)
        put "#{PROBLEMS_PATH}/quick-action", params: params.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — ADJACENT ITEMS
      # ════════════════════════════════════════════════════════════════

      # Get adjacent problem items (previous/next display IDs).
      #
      # @param problem_id [Integer] Display ID of the problem
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_problem_adjacent_items(problem_id:, headers: {})
        get "#{PROBLEMS_PATH}/#{problem_id}/adjacent-items", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — BULK OPERATIONS
      # ════════════════════════════════════════════════════════════════

      # Delete multiple problems (soft delete / move to trash).
      #
      # @param ids [String] Comma-separated problem display IDs (e.g., '1,2,3')
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_multiple_problems(ids:, headers: {})
        delete "#{PROBLEMS_PATH}/delete-multiple", params: { ids: ids }, headers: headers
        nil
      end

      # Permanently delete problems (cannot be undone).
      #
      # @param ids [String] Comma-separated problem display IDs (e.g., '1,2,3')
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_problems_forever(ids:, headers: {})
        delete "#{PROBLEMS_PATH}/delete-forever", params: { ids: ids }, headers: headers
        nil
      end

      # Empty the problem trash (permanently delete all trashed problems).
      #
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def empty_problem_trash(headers: {})
        delete "#{PROBLEMS_PATH}/empty-trash", headers: headers
        nil
      end

      # Pick up problems (assign to current user).
      #
      # @param ids [Array<Integer>] Problem display IDs
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def pick_up_problems(ids:, headers: {})
        put "#{PROBLEMS_PATH}/pick-up", params: { ids: ids }.to_json, headers: headers
        nil
      end

      # Assign multiple problems to an agent.
      #
      # @param ids [Array<Integer>] Problem display IDs
      # @param owner_id [Integer] User ID of the agent to assign
      # @param group_id [Integer, nil] Group ID to assign
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def assign_multiple_problems(ids:, owner_id:, group_id: nil, headers: {})
        params = compact_params(ids: ids, owner_id: owner_id, group_id: group_id)
        put "#{PROBLEMS_PATH}/assign-multiple", params: params.to_json, headers: headers
        nil
      end

      # Restore multiple deleted problems.
      #
      # @param ids [Array<Integer>] Problem display IDs
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def restore_multiple_problems(ids:, headers: {})
        put "#{PROBLEMS_PATH}/restore-multiple", params: { ids: ids }.to_json, headers: headers
        nil
      end

      # Move multiple problems to another workspace.
      #
      # @param ids [Array<Integer>] Problem display IDs
      # @param workspace_id [Integer] Target workspace ID
      # @param owner_id [Integer, nil] New assigned agent
      # @param group_id [Integer, nil] New assigned group
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def move_multiple_problems_workspace(ids:, workspace_id:, owner_id: nil,
                                           group_id: nil, headers: {})
        params = compact_params(
          ids: ids, workspace_id: workspace_id, owner_id: owner_id, group_id: group_id
        )
        put "#{PROBLEMS_PATH}/move-workspace", params: params.to_json, headers: headers
        nil
      end

      # Unwatch multiple problems.
      #
      # @param ids [Array<Integer>] Problem display IDs
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def unwatch_multiple_problems(ids:, headers: {})
        put "#{PROBLEMS_PATH}/unwatch-multiple", params: { ids: ids }.to_json, headers: headers
        nil
      end
    end
  end
end
