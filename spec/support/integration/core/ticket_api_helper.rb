# frozen_string_literal: true

require_relative '../base_api_helper'

# Ticket API Helper
#
# Provides helper methods for ticket API operations used in request specs
# (type: :request). Combines both the public v2 API for core CRUD and the
# private API for extended functionality.
#
# Public API Base Path:  /api/v2/tickets
# Private API Base Path: /api/_/tickets
#
# Endpoint categories covered:
#
#   ── Public API (v2) ──
#   Core CRUD            - create, list, get, update, delete tickets
#   Restore              - restore deleted tickets
#   Move Workspace       - move ticket to another workspace
#   Child Tickets        - create child ticket
#   Conversations        - list, reply, note, update, delete conversations
#   Tasks (v2)           - list, create, get, update, delete tasks
#   Time Entries (v2)    - list, create, get, update, delete time entries
#   Activities           - view ticket activities
#   CSAT                 - view CSAT response
#   Filter               - filter tickets with query
#   Approvals (SR)       - list, get, cancel, remind service request approvals
#   Requested Items      - view, update requested items on service requests
#
#   ── Private API (_) ──
#   Properties & Inline Images
#   Ticket Templates
#   Archival Configuration
#   Associations (Problems, Changes, Purchase Orders)
#   Ticket Mappings & Child Tickets
#   Sharers
#   Outgoing Email Failures
#   Freddy / AI Suggestions
#   Impacted Services
#   Oncall Responders
#   Tasks (Sequencing & Dependencies)
#   Time Entries
#   Initiating Changes
#   Similar Tickets
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Ticket API', type: :request do
#     include Integration::Core::TicketApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'updates ticket properties' do
#       update_ticket_properties(id: 42, headers: auth_headers, subject: 'Updated')
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Core
    module TicketApiHelper
      include Integration::BaseApiHelper

      TICKETS_V2_PATH              = '/api/v2/tickets'
      TICKETS_PATH                 = '/api/_/tickets'
      TICKET_TEMPLATES_PATH        = '/api/_/ticket-templates'
      ARCHIVAL_CONFIG_PATH         = '/api/_/archival-config'
      TICKET_PERSONALISED_COLUMNS_PATH = '/api/_/ticket_personalised_columns_views/save'

      # Save ticket personalised columns view.
      #
      # @param columns [Hash] Column configuration (e.g. { requester: 1, ticket_subject: 2, display_id: 3 })
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def save_ticket_personalised_columns(columns:, headers: {})
        post TICKET_PERSONALISED_COLUMNS_PATH, params: { columns: columns }.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CORE CRUD
      # ════════════════════════════════════════════════════════════════

      # Create a new ticket.
      #
      # When +attachments+ is provided the request is sent as multipart/form-data
      # (Content-Type is stripped so Rails auto-negotiates it).  Without
      # attachments the request is sent as JSON.
      #
      # @param requester_id [Integer, nil] ID of the requester
      # @param email [String, nil] Email of the requester (alternative to requester_id)
      # @param subject [String, nil] Subject of the ticket
      # @param description [String, nil] HTML description
      # @param status [Integer, nil] 2=Open, 3=Pending, 4=Resolved, 5=Closed
      # @param priority [Integer, nil] 1=Low, 2=Medium, 3=High, 4=Urgent
      # @param urgency [Integer, nil] 1=Low, 2=Medium, 3=High
      # @param impact [Integer, nil] 1=Low, 2=Medium, 3=High
      # @param source [Integer, nil] 1=Email, 2=Portal, 3=Phone, etc.
      # @param type [String, nil] 'Incident' or 'Service Request'
      # @param responder_id [Integer, nil] Assigned agent ID
      # @param group_id [Integer, nil] Assigned group ID
      # @param department_id [Integer, nil] Department ID
      # @param category [String, nil] Category
      # @param sub_category [String, nil] Sub-category
      # @param item_category [String, nil] Item category
      # @param workspace_id [Integer, nil] Workspace ID (MSP)
      # @param tags [Array<String>, nil] Tags
      # @param due_by [String, nil] ISO 8601 due date
      # @param fr_due_by [String, nil] ISO 8601 first response due date
      # @param attachments [Array<Rack::Test::UploadedFile>, nil] File uploads (triggers multipart)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters (custom_fields, assets, etc.)
      # @return [Hash, nil] Parsed JSON response body
      def create_ticket(subject: nil, description: nil, requester_id: nil, email: nil,
                        status: nil, priority: nil, urgency: nil, impact: nil, source: nil,
                        type: nil, responder_id: nil, group_id: nil, department_id: nil,
                        category: nil, sub_category: nil, item_category: nil,
                        workspace_id: nil, tags: nil, due_by: nil, fr_due_by: nil,
                        attachments: nil, headers: {}, **extra_params)
        params = compact_params(
          subject: subject, description: description, requester_id: requester_id,
          email: email, status: status, priority: priority, urgency: urgency,
          impact: impact, source: source, type: type, responder_id: responder_id,
          group_id: group_id, department_id: department_id, category: category,
          sub_category: sub_category, item_category: item_category,
          workspace_id: workspace_id, tags: tags, due_by: due_by, fr_due_by: fr_due_by
        ).merge(extra_params)

        post_with_optional_attachments(TICKETS_V2_PATH, params, attachments, headers)
      end

      # Save ticket personalised columns view via private API.
      #
      # @param columns [Hash] Column configuration (e.g. { requester: 1, ticket_subject: 2, display_id: 3 })
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def save_ticket_personalised_columns(columns:, headers: {})
        post TICKET_PERSONALISED_COLUMNS_PATH,
             params: { columns: columns }.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # POST /api/v2/tickets with a flat JSON body (top-level ticket fields).
      # Used when specs need the same shape as direct `params: attrs.to_json` calls.
      #
      # @param headers [Hash] HTTP headers (auth, content type, etc.)
      # @param ticket_attributes [Hash] Ticket fields merged into the JSON body
      # @return [Hash, Array, nil] Parsed JSON from {#parse_response_body}
      def post_ticket_at_v2_root(headers:, **ticket_attributes)
        post TICKETS_V2_PATH, params: ticket_attributes.to_json,
            headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # PUT /api/v2/tickets (same URL as create) with flat JSON — e.g. method-not-allowed specs.
      #
      # @param headers [Hash] HTTP headers
      # @param ticket_attributes [Hash] Ticket fields merged into the JSON body
      # @return [Hash, Array, nil] Parsed JSON from {#parse_response_body}
      def put_ticket_at_v2_root(headers:, **ticket_attributes)
        put TICKETS_V2_PATH, params: ticket_attributes.to_json,
            headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # List all tickets with optional filters and pagination.
      #
      # @param filter [String, nil] Predefined filter (new_and_my_open, watching, spam, deleted)
      # @param email [String, nil] Filter by requester email
      # @param requester_id [Integer, nil] Filter by requester ID
      # @param updated_since [String, nil] ISO 8601 datetime filter
      # @param include [String, nil] Additional fields (stats, requester)
      # @param order_type [String, nil] Sort direction ('asc' or 'desc')
      # @param type [String, nil] Filter by type ('Incident', 'Service Request')
      # @param workspace_id [Integer, nil] Filter by workspace (MSP)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_tickets(filter: nil, email: nil, requester_id: nil, updated_since: nil,
                       include: nil, order_type: nil, type: nil, workspace_id: nil, headers: {})
        query_params = compact_params(
          filter: filter, email: email, requester_id: requester_id,
          updated_since: updated_since, include: include, order_type: order_type,
          type: type, workspace_id: workspace_id
        )

        get TICKETS_V2_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # Retrieve a single ticket by ID.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param include [String, nil] Additional fields (conversations, requester,
      #   problem, stats, assets, change, related_tickets)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_ticket(ticket_id:, include: nil, headers: {})
        query_params = compact_params(include: include)
        get "#{TICKETS_V2_PATH}/#{ticket_id}", params: query_params, headers: headers
        parse_response_body
      end

      # Update an existing ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param bypass_mandatory [Boolean, nil] Skip mandatory field checks (admin only)
      # @param attrs [Hash] Ticket attributes to update
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_ticket(ticket_id:, bypass_mandatory: nil, headers: {}, **attrs)
        query_params = compact_params(bypass_mandatory: bypass_mandatory)
        path = "#{TICKETS_V2_PATH}/#{ticket_id}"
        path = "#{path}?#{Rack::Utils.build_query(query_params)}" if query_params.present?
        # Query string must live on the URL — merging `params:` into `headers`
        # does not populate Rack query params for JSON PUTs (and can corrupt env).
        put path, params: attrs.to_json, headers: headers
        parse_response_body
      end

      # Delete a ticket by ID.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_ticket(ticket_id:, headers: {})
        delete "#{TICKETS_V2_PATH}/#{ticket_id}", headers: headers
        nil
      end

      # ────────────────────────────────────────────────────────────────
      #  RESTORE / MOVE
      # ────────────────────────────────────────────────────────────────

      # Restore a deleted ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def restore_ticket(ticket_id:, headers: {})
        put "#{TICKETS_V2_PATH}/#{ticket_id}/restore", params: {}.to_json, headers: headers
        nil
      end

      # Mark a ticket as spam (private API).
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def mark_ticket_spam(ticket_id:, headers: {})
        put "#{TICKETS_PATH}/#{ticket_id}/spam", params: {}.to_json, headers: headers
        nil
      end

      # Move a ticket to a different workspace.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param body [Hash] Move details (workspace_id, group_id, responder_id, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def move_ticket_workspace(ticket_id:, body:, headers: {})
        put "#{TICKETS_V2_PATH}/#{ticket_id}/move_workspace",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  CHILD TICKETS
      # ────────────────────────────────────────────────────────────────

      # Create a child ticket on a parent ticket.
      #
      # When +attachments+ is provided the request is sent as multipart/form-data
      # (Content-Type is stripped so Rails auto-negotiates it).  Without
      # attachments the request is sent as JSON.
      #
      # @param ticket_id [Integer] ID of the parent ticket
      # @param body [Hash] Child ticket details
      # @param attachments [Array<Rack::Test::UploadedFile>, nil] File uploads (triggers multipart)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_child_ticket(ticket_id:, body:, attachments: nil, headers: {})
        post_with_optional_attachments(
          "#{TICKETS_V2_PATH}/#{ticket_id}/create_child_ticket", body, attachments, headers
        )
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CONVERSATIONS (Reply / Note)
      # ════════════════════════════════════════════════════════════════

      # List all conversations (replies and notes) on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_ticket_conversations(ticket_id:, headers: {})
        get "#{TICKETS_V2_PATH}/#{ticket_id}/conversations", headers: headers
        parse_response_body
      end

      # Create a reply on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param body [Hash] Reply content (body, from_email, to_emails, cc_emails, bcc_emails, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_ticket_reply(ticket_id:, body:, headers: {})
        post "#{TICKETS_V2_PATH}/#{ticket_id}/reply", params: body.to_json, headers: headers
        parse_response_body
      end

      # Create a note on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param body [Hash] Note content (body, private, notify_emails, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_ticket_note(ticket_id:, body:, attachments: nil, headers: {})
        post_with_optional_attachments(
          "#{TICKETS_V2_PATH}/#{ticket_id}/notes", body, attachments, headers
        )
      end

      # Update a conversation (reply or note).
      # (e.g. { "body" => "Updated note text", "private" => true }). Server wrap_parameters
      # wraps into params[:conversation].
      #
      # @param conversation_id [Integer] ID of the conversation (note/reply id)
      # @param body [Hash] Updated conversation content (body, private, etc.)
      # @param headers [Hash] HTTP headers (must include Content-Type: application/json)
      # @return [Hash, nil] Parsed JSON response body
      def update_conversation(conversation_id:, body:, headers: {})
        put "/api/v2/conversations/#{conversation_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a conversation (reply or note).
      #
      # @param conversation_id [Integer] ID of the conversation
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_conversation(conversation_id:, headers: {})
        delete "/api/v2/conversations/#{conversation_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — TASKS
      # ════════════════════════════════════════════════════════════════

      # List tasks on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 30)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_ticket_tasks(ticket_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{TICKETS_V2_PATH}/#{ticket_id}/tasks", params: query_params, headers: headers
        parse_response_body
      end

      # Create a task on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param body [Hash] Task details (title, description, due_date, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_ticket_task(ticket_id:, body:, headers: {})
        post "#{TICKETS_V2_PATH}/#{ticket_id}/tasks", params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific task on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param task_id [Integer] ID of the task
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_ticket_task(ticket_id:, task_id:, headers: {})
        get "#{TICKETS_V2_PATH}/#{ticket_id}/tasks/#{task_id}", headers: headers
        parse_response_body
      end

      # Update a task on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param task_id [Integer] ID of the task
      # @param body [Hash] Updated task details
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_ticket_task(ticket_id:, task_id:, body:, headers: {})
        put "#{TICKETS_V2_PATH}/#{ticket_id}/tasks/#{task_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a task on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param task_id [Integer] ID of the task
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_ticket_task(ticket_id:, task_id:, headers: {})
        delete "#{TICKETS_V2_PATH}/#{ticket_id}/tasks/#{task_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — TIME ENTRIES
      # ════════════════════════════════════════════════════════════════

      # List time entries on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 10)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_ticket_time_entries(ticket_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{TICKETS_V2_PATH}/#{ticket_id}/time_entries", params: query_params, headers: headers
        parse_response_body
      end

      # Create a time entry on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param body [Hash] Time entry details (agent_id, time_spent, note, etc.)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def create_ticket_time_entry(ticket_id:, body:, headers: {})
        post "#{TICKETS_V2_PATH}/#{ticket_id}/time_entries",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # Retrieve a specific time entry on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param time_entry_id [Integer] ID of the time entry
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_ticket_time_entry(ticket_id:, time_entry_id:, headers: {})
        get "#{TICKETS_V2_PATH}/#{ticket_id}/time_entries/#{time_entry_id}", headers: headers
        parse_response_body
      end

      # Update a time entry on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param time_entry_id [Integer] ID of the time entry
      # @param body [Hash] Updated time entry details
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_ticket_time_entry(ticket_id:, time_entry_id:, body:, headers: {})
        put "#{TICKETS_V2_PATH}/#{ticket_id}/time_entries/#{time_entry_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a time entry on a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param time_entry_id [Integer] ID of the time entry
      # @param headers [Hash] HTTP headers
      # @return [nil]
      def delete_ticket_time_entry(ticket_id:, time_entry_id:, headers: {})
        delete "#{TICKETS_V2_PATH}/#{ticket_id}/time_entries/#{time_entry_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — ACTIVITIES / CSAT
      # ════════════════════════════════════════════════════════════════

      # View ticket activities.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_ticket_activities(ticket_id:, headers: {})
        get "#{TICKETS_V2_PATH}/#{ticket_id}/activities", headers: headers
        parse_response_body
      end

      # View CSAT response for a ticket.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_ticket_csat_response(ticket_id:, headers: {})
        get "#{TICKETS_V2_PATH}/#{ticket_id}/csat_response", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — FILTER
      # ════════════════════════════════════════════════════════════════

      # Filter tickets with a query string.
      #
      # @param query [String] Query string (e.g. "priority:1 AND status:2")
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page (default: 30)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body with tickets and total count
      def filter_tickets(query:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(query: query, page: page, per_page: per_page)
        get "#{TICKETS_V2_PATH}/filter", params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — APPROVALS (Service Requests)
      # ════════════════════════════════════════════════════════════════

      # List all approvals for a service request.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_ticket_approvals(ticket_id:, headers: {})
        get "#{TICKETS_V2_PATH}/#{ticket_id}/approvals", headers: headers
        parse_response_body
      end

      # Retrieve a specific approval for a service request.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param approval_id [Integer] ID of the approval
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def get_ticket_approval(ticket_id:, approval_id:, headers: {})
        get "#{TICKETS_V2_PATH}/#{ticket_id}/approvals/#{approval_id}", headers: headers
        parse_response_body
      end

      # Cancel an approval for a service request.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param approval_id [Integer] ID of the approval
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def cancel_ticket_approval(ticket_id:, approval_id:, headers: {})
        put "#{TICKETS_V2_PATH}/#{ticket_id}/approvals/#{approval_id}",
            params: { approval_status: { id: 3 } }.to_json, headers: headers
        parse_response_body
      end

      # Send a reminder for a service request approval.
      #
      # @param ticket_id [Integer] ID of the ticket
      # @param approval_id [Integer] ID of the approval
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed response
      def remind_ticket_approval(ticket_id:, approval_id:, headers: {})
        put "#{TICKETS_V2_PATH}/#{ticket_id}/approvals/#{approval_id}/remind",
            params: {}.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — REQUESTED ITEMS (Service Requests)
      # ════════════════════════════════════════════════════════════════

      # View requested items on a service request.
      #
      # @param ticket_id [Integer] ID of the service request
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_ticket_requested_items(ticket_id:, headers: {})
        get "#{TICKETS_V2_PATH}/#{ticket_id}/requested_items", headers: headers
        parse_response_body
      end

      # Update a requested item on a service request.
      #
      # @param ticket_id [Integer] ID of the service request
      # @param requested_item_id [Integer] ID of the requested item
      # @param body [Hash] Updated requested item details
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def update_ticket_requested_item(ticket_id:, requested_item_id:, body:, headers: {})
        put "#{TICKETS_V2_PATH}/#{ticket_id}/requested_items/#{requested_item_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CONVENIENCE / FACTORY METHODS
      # ════════════════════════════════════════════════════════════════

      # Build default ticket attributes suitable for creation.
      # Override any key by passing keyword arguments.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] Ticket attributes hash
      def default_ticket_attrs(**overrides)
        {
          subject: "Ticket #{SecureRandom.hex(4)}",
          description: '<p>Auto-generated ticket for integration testing</p>',
          priority: 1,
          status: 2,
          source: 2
        }.merge(overrides)
      end

      # Create a ticket and return its parsed data, raising on failure.
      # Useful for setting up test prerequisites.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Ticket attributes (defaults are provided)
      # @return [Hash] The created ticket hash from the response
      # @raise [RuntimeError] If the creation request does not return 201
      def create_ticket!(headers:, **attrs)
        merged = default_ticket_attrs(**attrs)
        create_ticket(subject: merged.delete(:subject), headers: headers, **merged)
        parse_response_body!(expected_statuses: [201], resource_name: 'ticket')&.dig('ticket')
      end

      # ════════════════════════════════════════════════
      # MERGE TICKETS
      # ════════════════════════════════════════════════

      MERGE_TICKETS_V2_PATH = '/api/v2/merge-tickets'

      # Merge source tickets into a target ticket.
      #
      # @param target_id [Integer] Display ID of the target (primary) ticket
      # @param source_ids [Array<Integer>] Display IDs of the source tickets
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def merge_tickets(target_id:, source_ids:, headers: {})
        payload = {
          target: { ticket_id: target_id },
          source: { ticket_ids: source_ids }
        }
        post MERGE_TICKETS_V2_PATH, params: payload.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Merge tickets and raise on failure (expects 200).
      #
      # @param target_id [Integer] Display ID of the target (primary) ticket
      # @param source_ids [Array<Integer>] Display IDs of the source tickets
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash] Parsed JSON response body
      # @raise [RuntimeError] If merge does not return 200
      def merge_tickets!(target_id:, source_ids:, headers: {})
        merge_tickets(target_id: target_id, source_ids: source_ids, headers: headers)
        parse_response_body!(expected_statuses: [200], resource_name: 'merge_tickets')
      end

      # Sends a POST request, automatically choosing between JSON and
      # multipart/form-data encoding based on the presence of attachments.
      #
      # @param path [String] API endpoint path
      # @param params [Hash] Request parameters
      # @param attachments [Array, nil] File uploads; nil means JSON encoding
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def post_with_optional_attachments(path, params, attachments, headers)
        request_params, request_headers = if attachments
          [params.merge(attachments: attachments),
           headers.except('CONTENT_TYPE', 'Content-Type')]
        else
          [params.to_json, { 'Content-Type' => 'application/json' }.merge(headers)]
        end
        post path, params: request_params, headers: request_headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — BELOW THIS LINE
      # ════════════════════════════════════════════════════════════════

      # ════════════════════════════════════════════════
      # PROPERTIES
      # ════════════════════════════════════════════════

      # Update ticket properties (subject, status, priority, custom_fields, etc.).
      #
      # @param id [Integer] Display ID of the ticket
      # @param attrs [Hash] Ticket property attributes to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_ticket_properties(id:, headers: {}, **attrs)
        put "#{TICKETS_PATH}/#{id}/properties", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # INLINE IMAGES
      # ════════════════════════════════════════════════

      # Create an inline image attachment for tickets.
      #
      # @param file [Rack::Test::UploadedFile, ActionDispatch::Http::UploadedFile] Image file
      # @param headers [Hash] HTTP headers (must include authentication, Content-Type: multipart/form-data)
      # @return [Hash, nil] Parsed JSON response body
      def create_ticket_inline_image(file:, headers: {})
        post "#{TICKETS_PATH}/inline-images", params: { file: file }, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # TICKET TEMPLATES
      # ════════════════════════════════════════════════

      # List all ticket templates.
      #
      # @param workspace_id [String, nil] Filter by workspace ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with ticket_templates array
      def list_ticket_templates(workspace_id: nil, headers: {})
        get TICKET_TEMPLATES_PATH, params: compact_params(workspace_id: workspace_id), headers: headers
        parse_response_body
      end

      # View a single ticket template by ID.
      #
      # @param id [Integer] Ticket template ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with ticket_template
      def get_ticket_template(id:, headers: {})
        get "#{TICKET_TEMPLATES_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # ARCHIVAL CONFIGURATION
      # ════════════════════════════════════════════════

      # Fetch the archival age configuration for tickets.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_archival_config(headers: {})
        get ARCHIVAL_CONFIG_PATH, headers: headers
        parse_response_body
      end

      # Update the archival age configuration for tickets.
      #
      # @param attrs [Hash] Archival config attributes
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_archival_config(headers: {}, **attrs)
        put ARCHIVAL_CONFIG_PATH, params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # ASSOCIATIONS — PROBLEMS
      # ════════════════════════════════════════════════

      # List problems associated with a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_ticket_problems(ticket_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/problems", headers: headers
        parse_response_body
      end

      # Associate or dissociate a problem with a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param problem_id [Integer] ID of the problem
      # @param action [String] 'link' or 'unlink'
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def associate_ticket_problem(ticket_id:, problem_id:, action:, headers: {})
        params = { action: action }
        put "#{TICKETS_PATH}/#{ticket_id}/problems/#{problem_id}", params: params.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # ASSOCIATIONS — CHANGES
      # ════════════════════════════════════════════════

      # List changes associated with a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_ticket_changes(ticket_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/changes", headers: headers
        parse_response_body
      end

      # Associate or dissociate a change with a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param change_id [Integer] ID of the change
      # @param action [String] 'link' or 'unlink'
      # @param association_type [String] 'change' or 'change_cause'
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def associate_ticket_change(ticket_id:, change_id:, action:, association_type: 'change', headers: {})
        params = { action: action, association_type: association_type }
        put "#{TICKETS_PATH}/#{ticket_id}/changes/#{change_id}", params: params.to_json, headers: headers
        parse_response_body
      end

      # Bulk associate changes to a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param attrs [Hash] Association attributes (change_ids, etc.)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def bulk_associate_ticket_changes(ticket_id:, headers: {}, **attrs)
        put "#{TICKETS_PATH}/#{ticket_id}/changes/associate", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # ASSOCIATIONS — ASSETS
      # ════════════════════════════════════════════════

      # List assets associated with a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_ticket_assets(ticket_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/associated_assets", headers: headers
        parse_response_body
      end

      # Associate assets to a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param item_ids [Array<Integer>] IDs of assets (config_items) to associate
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def associate_ticket_assets(ticket_id:, item_ids:, headers: {})
        params = { item_ids: item_ids }
        put "#{TICKETS_PATH}/#{ticket_id}/associate_assets", params: params.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # ASSOCIATIONS — PURCHASE ORDERS
      # ════════════════════════════════════════════════

      # List purchase orders associated with a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_ticket_purchase_orders(ticket_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/purchase-orders", headers: headers
        parse_response_body
      end

      # List unassociated purchase orders for a ticket.
      #
      # @param id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_unassociated_purchase_orders(id:, headers: {})
        get "#{TICKETS_PATH}/#{id}/unassociated-pos", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # TICKET MAPPINGS & CHILD TICKETS
      # ════════════════════════════════════════════════

      # Get predecessor and successor ticket mappings.
      #
      # @param id [Integer, String] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_ticket_mappings(id:, headers: {})
        get "#{TICKETS_PATH}/#{id}/mappings", headers: headers
        parse_response_body
      end

      # Get child ticket counts (incident and major incident) for a parent ticket.
      #
      # @param id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_child_tickets_count(id:, headers: {})
        get "#{TICKETS_PATH}/#{id}/child_tickets_count", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # SHARERS
      # ════════════════════════════════════════════════

      # List sharers of a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with sharers array
      def list_ticket_sharers(ticket_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/sharers", headers: headers
        parse_response_body
      end

      # Add sharers to a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param sharer_ids [String] Comma-separated user IDs (e.g., '1, 2')
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with sharers array
      def create_ticket_sharers(ticket_id:, sharer_ids:, headers: {})
        params = { sharer_ids: sharer_ids }
        post "#{TICKETS_PATH}/#{ticket_id}/sharers", params: params.to_json, headers: headers
        parse_response_body
      end

      # Toggle email notification for a ticket sharer.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param sharer_id [Integer] User ID of the sharer
      # @param enabled [Boolean] Whether email notification is enabled
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def toggle_sharer_email_notification(ticket_id:, sharer_id:, enabled:, headers: {})
        params = { enabled: enabled }
        put "#{TICKETS_PATH}/#{ticket_id}/sharers/#{sharer_id}/email-notification",
            params: params.to_json, headers: headers
        parse_response_body
      end

      # Auto-suggest users who don't have access to a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param conversation_id [Integer] Note ID of the conversation
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with users array
      def auto_suggest_sharers(ticket_id:, conversation_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/sharers/auto-suggest",
            params: { conversation_id: conversation_id }, headers: headers
        parse_response_body
      end

      # Delete a sharer from a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param sharer_id [Integer] User ID of the sharer to remove
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response body is empty on success (204)
      def delete_ticket_sharer(ticket_id:, sharer_id:, headers: {})
        delete "#{TICKETS_PATH}/#{ticket_id}/sharers/#{sharer_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════
      # OUTGOING EMAIL FAILURES
      # ════════════════════════════════════════════════

      # List outgoing email failures for a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_outgoing_email_failures(ticket_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/outgoing-email-failures", headers: headers
        parse_response_body
      end

      # Dismiss (mark as delivered) outgoing email failures for a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def dismiss_outgoing_email_failures(ticket_id:, headers: {})
        put "#{TICKETS_PATH}/#{ticket_id}/outgoing-email-failures/dismiss",
            params: {}.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # FREDDY / AI SUGGESTIONS
      # ════════════════════════════════════════════════

      # Get Freddy suggestions (solution articles and similar incident groups).
      #
      # @param id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_freddy_suggestions(id:, headers: {})
        get "#{TICKETS_PATH}/#{id}/freddy-suggestions", headers: headers
        parse_response_body
      end

      # Generate article summary for a ticket via Freddy.
      #
      # @param id [Integer] Display ID of the ticket
      # @param attrs [Hash] Request body attributes
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def generate_article_summary(id:, headers: {}, **attrs)
        post "#{TICKETS_PATH}/#{id}/generate-article-summary", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # Generate ticket summary via Freddy.
      #
      # @param id [Integer] Display ID of the ticket
      # @param attrs [Hash] Request body attributes
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def generate_ticket_summary(id:, headers: {}, **attrs)
        post "#{TICKETS_PATH}/#{id}/generate-ticket-summary", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # Generate resolution notes via Freddy.
      #
      # @param id [Integer] Display ID of the ticket
      # @param attrs [Hash] Request body attributes
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def generate_resolution_notes(id:, headers: {}, **attrs)
        post "#{TICKETS_PATH}/#{id}/generate-resolution-notes", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # Generate intent-based reply suggestion via Freddy.
      #
      # @param id [Integer] Display ID of the ticket
      # @param attrs [Hash] Request body attributes
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def generate_reply_suggestion(id:, headers: {}, **attrs)
        post "#{TICKETS_PATH}/#{id}/reply-suggestion", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # Get ticket field suggestions (TFS attributes).
      #
      # @param id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_field_suggestions(id:, headers: {})
        get "#{TICKETS_PATH}/#{id}/field-suggestion", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # SIMILAR TICKETS
      # ════════════════════════════════════════════════

      # Get similar ticket suggestions from Freddy.
      #
      # @param id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_similar_ticket_suggestions(id:, headers: {})
        get "#{TICKETS_PATH}/#{id}/similar-ticket-suggestions", headers: headers
        parse_response_body
      end

      # Get details of similar tickets.
      #
      # @param id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_similar_ticket_details(id:, headers: {})
        get "#{TICKETS_PATH}/#{id}/similar-ticket-details", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # IMPACTED SERVICES
      # ════════════════════════════════════════════════

      # List impacted services of a ticket.
      #
      # @param id [Integer, String] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_ticket_impacted_services(id:, headers: {})
        get "#{TICKETS_PATH}/#{id}/impacted-services", headers: headers
        parse_response_body
      end

      # Associate impacted services to a ticket.
      #
      # @param id [Integer] Display ID of the ticket
      # @param attrs [Hash] Service association attributes
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def associate_impacted_services(id:, headers: {}, **attrs)
        put "#{TICKETS_PATH}/#{id}/associate-impacted-services", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # ONCALL RESPONDERS
      # ════════════════════════════════════════════════

      # Add responder groups for an incident.
      #
      # @param id [Integer] Display ID of the ticket
      # @param attrs [Hash] Responder group attributes
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def add_oncall_responders(id:, headers: {}, **attrs)
        post "#{TICKETS_PATH}/#{id}/oncall-responders", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # TASKS
      # ════════════════════════════════════════════════

      # Update task sequencing/reordering for a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param attrs [Hash] Task sequencing attributes
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_ticket_task_sequencing(ticket_id:, headers: {}, **attrs)
        put "#{TICKETS_PATH}/#{ticket_id}/tasks/update", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # Update task dependencies for a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param attrs [Hash] Task dependency attributes
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_ticket_task_dependencies(ticket_id:, headers: {}, **attrs)
        put "#{TICKETS_PATH}/#{ticket_id}/tasks/update-dependency", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # Create a task on a ticket via the private API.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param body [Hash] Task attributes (title, description, due_date, status, etc.)
      # @param headers [Hash] HTTP headers (must include cookie authentication)
      # @return [Hash, nil] Parsed JSON response body
      def create_private_ticket_task(ticket_id:, body:, headers: {})
        post "#{TICKETS_PATH}/#{ticket_id}/tasks", params: body.to_json, headers: headers
        parse_response_body
      end

      # List tasks on a ticket via the private API.
      #
      # Supports private-API-only status filtering (open_or_inprogress, closed, unresolved).
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param status [String, nil] Status filter (open_or_inprogress, closed, unresolved)
      # @param per_page [Integer, nil] Results per page
      # @param page [Integer, nil] Page number
      # @param headers [Hash] HTTP headers (must include cookie authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_private_ticket_tasks(ticket_id:, status: nil, per_page: nil, page: nil, headers: {})
        query_params = compact_params(status: status, per_page: per_page, page: page)
        get "#{TICKETS_PATH}/#{ticket_id}/tasks", params: query_params, headers: headers
        parse_response_body
      end

      # Retrieve a specific task on a ticket via the private API.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param task_id [Integer] ID of the task
      # @param headers [Hash] HTTP headers (must include cookie authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_private_ticket_task(ticket_id:, task_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/tasks/#{task_id}", headers: headers
        parse_response_body
      end

      # Update a task on a ticket via the private API.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param task_id [Integer] ID of the task
      # @param body [Hash] Updated task attributes
      # @param headers [Hash] HTTP headers (must include cookie authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_private_ticket_task(ticket_id:, task_id:, body:, headers: {})
        put "#{TICKETS_PATH}/#{ticket_id}/tasks/#{task_id}", params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a task on a ticket via the private API.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param task_id [Integer] ID of the task
      # @param headers [Hash] HTTP headers (must include cookie authentication)
      # @return [nil]
      def delete_private_ticket_task(ticket_id:, task_id:, headers: {})
        delete "#{TICKETS_PATH}/#{ticket_id}/tasks/#{task_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════
      # TIME ENTRIES
      # ════════════════════════════════════════════════

      # Toggle a time entry timer on/off for a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param time_entry_id [Integer] ID of the time entry
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def toggle_ticket_timer(ticket_id:, time_entry_id:, headers: {})
        put "#{TICKETS_PATH}/#{ticket_id}/time_entries/#{time_entry_id}/toggle-timer",
            params: {}.to_json, headers: headers
        parse_response_body
      end

      # Fetch meta data for ticket time entries.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_ticket_time_entries_meta(ticket_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/time_entries/meta", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # INITIATING CHANGES
      # ════════════════════════════════════════════════

      # Get list of suggested initiating change IDs for a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_initiating_changes(ticket_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/suggest/initiating-change", headers: headers
        parse_response_body
      end

      # Get preview/details of initiating changes for a ticket.
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_initiating_change_preview(ticket_id:, headers: {})
        get "#{TICKETS_PATH}/#{ticket_id}/suggest/initiating-change/preview", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════
      # TEST UTILITIES
      # ════════════════════════════════════════════════

      # Generate a non-existent ticket ID for testing 404 scenarios.
      #
      # Queries the database for the maximum ticket display_id and returns
      # that value incremented by 1, guaranteeing the ID does not exist.
      #
      # @return [Integer] A ticket ID that does not exist in the database
      def non_existent_ticket_id
        max_id = Helpdesk::Ticket.maximum(:display_id) || 0
        max_id + 1
      end
    end
  end
end
