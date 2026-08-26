# frozen_string_literal: true

require_relative 'base_api_helper'

# Channel API Helper
#
# Provides helper methods for the channel API operations used in
# request specs (type: :request). Covers cross-service integration
# endpoints tagged with "Channel" in the private API specification.
#
# Private API Base Paths:
#   /api/channel/internal/*          - Internal channel (email, OCS, groups, tickets, users, accounts)
#   /api/channel/ws/*                - Workspace-scoped (email templates)
#   /api/_/channel/phone/settings/*  - Freshcaller phone integration
#   /api/_/channel/freshdesk/*       - Freshdesk integration
#   /api/_/channel/freshchannel/*    - Freshchannel / Virtual Agent sync
#   /api/_/channel/agents            - Channel agents
#   /api/_/channel/chat/*            - Freshchat integration
#   /api/_/channel/infra-alert-processor/* - Infrastructure alert ingestion
#   /api/_/channel/applications/*    - Software channel
#
# Endpoint categories covered:
#
#   ── Email ──
#   Send raw email, send template-based email, fetch email template,
#   list email configs, get email config
#
#   ── On-Call Schedule (OCS) ──
#   Notify Slack, process Slack action, notify MS Teams, process MS Teams action
#
#   ── Internal Resources ──
#   List/update groups, get ticket, update user filter preferences, get/update account
#
#   ── Phone (Freshcaller) ──
#   Link account, signup, ticket-call association, redirect to FC,
#   add/remove member, call events, delete account
#
#   ── Freshdesk ──
#   List Freshdesk ticket conversations
#
#   ── Freshchannel ──
#   Channel sync (Virtual Agent)
#
#   ── Agents ──
#   List channel agents
#
#   ── Chat (Freshchat) ──
#   Get signup status
#
#   ── Infrastructure Alerts ──
#   Receive alert
#
#   ── Software Channel ──
#   Delete software config
#
#   ── Workato ──
#   Create tenant
#
#   ── Credentials ──
#   Get credential, list workspace credentials
#
#   ── Ticket Form Fields ──
#   List workspace ticket form fields
#
#   ── Central Payload ──
#   Central payload callback
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Channel API', type: :request do
#     include Integration::ChannelApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists channel agents' do
#       list_channel_agents(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module ChannelApiHelper
    include Integration::BaseApiHelper

    CHANNEL_INTERNAL_PATH = '/api/channel/internal'
    CHANNEL_WS_PATH       = '/api/channel/ws'
    CHANNEL_PHONE_PATH    = '/api/_/channel/phone/settings'
    CHANNEL_PATH          = '/api/_/channel'
    CHANNEL_BASE_PATH     = '/api/channel'

    # ════════════════════════════════════════════════════════════════
    #  EMAIL
    # ════════════════════════════════════════════════════════════════

    # Send a raw email.
    #
    # @param body [Hash] Email parameters (see RawEmail schema)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def send_channel_email(body:, headers: {})
      post "#{CHANNEL_INTERNAL_PATH}/email/send", params: body.to_json, headers: headers
      nil
    end

    # Send a template-based email notification.
    #
    # @param template_id [Integer] Template ID of the notification
    # @param body [Hash] Template email parameters (see TemplateBasedEmail schema)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def send_channel_template_email(template_id:, body:, headers: {})
      post "#{CHANNEL_INTERNAL_PATH}/email/templates/#{template_id}/send",
           params: body.to_json, headers: headers
      nil
    end

    # Fetch an email notification template.
    #
    # @param workspace_id [Integer] Workspace ID
    # @param template_id [Integer] Template ID
    # @param agent_notification [Boolean] Agent notification (true) or requester notification (false)
    # @param language [String] Language code for the template
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def get_channel_email_template(workspace_id:, template_id:, agent_notification:, language:, headers: {})
      query_params = { agent_notification: agent_notification, language: language }
      get "#{CHANNEL_WS_PATH}/#{workspace_id}/email-templates/#{template_id}",
          params: query_params, headers: headers
      parse_response_body
    end

    # List email configs.
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def list_channel_email_configs(headers: {})
      get "#{CHANNEL_INTERNAL_PATH}/email-configs", headers: headers
      parse_response_body
    end

    # Get a specific email config.
    #
    # @param id [Integer] Email config ID
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def get_channel_email_config(id:, headers: {})
      get "#{CHANNEL_INTERNAL_PATH}/email-configs/#{id}", headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  ON-CALL SCHEDULE (OCS) — SLACK
    # ════════════════════════════════════════════════════════════════

    # Post Slack notification for an OCS ticket.
    #
    # @param ticket_id [Integer] OCS ticket display ID
    # @param body [Hash] Notification payload (see SlackOnCallNotificationCreate schema)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def notify_ocs_ticket_slack(ticket_id:, body:, headers: {})
      post "#{CHANNEL_INTERNAL_PATH}/ocs/tickets/#{ticket_id}/notify-slack",
           params: body.to_json, headers: headers
      nil
    end

    # Process a Slack action on an OCS ticket (acknowledge/resolve/escalate).
    #
    # @param ticket_id [Integer] OCS ticket display ID
    # @param body [Hash] Callback payload (see SlackOnCallNotificationUpdate schema)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def process_ocs_ticket_slack(ticket_id:, body:, headers: {})
      put "#{CHANNEL_INTERNAL_PATH}/ocs/tickets/#{ticket_id}/process-slack",
          params: body.to_json, headers: headers
      nil
    end

    # ════════════════════════════════════════════════════════════════
    #  ON-CALL SCHEDULE (OCS) — MS TEAMS
    # ════════════════════════════════════════════════════════════════

    # Post MS Teams notification for an OCS ticket.
    #
    # @param ticket_id [Integer] OCS ticket display ID
    # @param body [Hash] Notification payload (see MSTeamsOnCallNotificationCreate schema)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def notify_ocs_ticket_teams(ticket_id:, body:, headers: {})
      post "#{CHANNEL_INTERNAL_PATH}/ocs/tickets/#{ticket_id}/notify-teams",
           params: body.to_json, headers: headers
      nil
    end

    # Process an MS Teams action on an OCS ticket (acknowledge/resolve/escalate).
    #
    # @param ticket_id [Integer] OCS ticket display ID
    # @param body [Hash] Callback payload (see MSTeamsOnCallNotificationUpdate schema)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def process_ocs_ticket_teams(ticket_id:, body:, headers: {})
      put "#{CHANNEL_INTERNAL_PATH}/ocs/tickets/#{ticket_id}/process-teams",
          params: body.to_json, headers: headers
      nil
    end

    # ════════════════════════════════════════════════════════════════
    #  INTERNAL RESOURCES — GROUPS
    # ════════════════════════════════════════════════════════════════

    # List agent groups via internal channel API.
    #
    # @param page [Integer, nil] Page number
    # @param per_page [Integer, nil] Results per page
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def list_channel_groups(page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)
      get "#{CHANNEL_INTERNAL_PATH}/groups", params: query_params, headers: headers
      parse_response_body
    end

    # Update a group via internal channel API.
    #
    # @param id [Integer] Group ID
    # @param body [Hash] Group attributes to update
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def update_channel_group(id:, body:, headers: {})
      put "#{CHANNEL_INTERNAL_PATH}/groups/#{id}",
          params: body.to_json, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  INTERNAL RESOURCES — TICKETS
    # ════════════════════════════════════════════════════════════════

    # Get a ticket via internal channel API.
    #
    # @param id [Integer] Display ID of the ticket
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def get_channel_ticket(id:, headers: {})
      get "#{CHANNEL_INTERNAL_PATH}/tickets/#{id}", headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  INTERNAL RESOURCES — USER FILTER PREFERENCES
    # ════════════════════════════════════════════════════════════════

    # Update user filter preferences (star/unstar).
    #
    # @param user_id [Integer] User ID
    # @param filter_type [String] Type of filter (e.g., 'alert', 'ticket')
    # @param filter_id [Integer] ID of the filter
    # @param filter_action [String] Action: 'star' or 'unstar'
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def update_channel_user_filter_preferences(user_id:, filter_type:, filter_id:,
                                               filter_action:, headers: {})
      query_params = {
        filter_type: filter_type, filter_id: filter_id, filter_action: filter_action
      }
      put "#{CHANNEL_INTERNAL_PATH}/users/#{user_id}/filter_preferences",
          params: query_params, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  INTERNAL RESOURCES — ACCOUNTS
    # ════════════════════════════════════════════════════════════════

    # Get an account via internal channel API.
    #
    # @param id [Integer] Account ID
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def get_channel_account(id:, headers: {})
      get "#{CHANNEL_INTERNAL_PATH}/accounts/#{id}", headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  WORKATO — TENANTS
    # ════════════════════════════════════════════════════════════════

    # Create or ignore a Workato tenant for DevOps apps.
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def create_workato_tenant(headers: {})
      post "#{CHANNEL_INTERNAL_PATH}/workato/tenants", headers: headers
      nil
    end

    # ════════════════════════════════════════════════════════════════
    #  PHONE (FRESHCALLER)
    # ════════════════════════════════════════════════════════════════

    # Link a Freshcaller account.
    #
    # @param domain [String] Freshcaller domain
    # @param email [String] Account email
    # @param password [String] Account password
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def link_phone_account(domain:, email:, password:, headers: {})
      params = { domain: domain, email: email, password: password }
      post "#{CHANNEL_PHONE_PATH}/link_account", params: params.to_json, headers: headers
      nil
    end

    # Sign up a Freshcaller account.
    #
    # @param email [String] Account email
    # @param password [String] Account password
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def signup_phone_account(email:, password:, headers: {})
      params = { email: email, password: password }
      post "#{CHANNEL_PHONE_PATH}/signup_account", params: params.to_json, headers: headers
      nil
    end

    # Associate a call with a ticket.
    #
    # @param fc_call_id [String] Freshcaller call ID
    # @param tkt_display_id [Integer] Ticket display ID
    # @param tkt_id [Integer] Ticket ID
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def associate_ticket_call(fc_call_id:, tkt_display_id:, tkt_id:, headers: {})
      params = { fc_call_id: fc_call_id, tkt_display_id: tkt_display_id, tkt_id: tkt_id }
      post "#{CHANNEL_PHONE_PATH}/ticket_call_assoc", params: params.to_json, headers: headers
      nil
    end

    # Get redirect link to Freshcaller.
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body with recording URL
    def redirect_to_freshcaller(headers: {})
      get "#{CHANNEL_PHONE_PATH}/redirect_to_fc", headers: headers
      parse_response_body
    end

    # Add a member in Freshcaller.
    #
    # @param user_id [Integer] User ID
    # @param email [String] Member email
    # @param name [String] Member name
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def add_phone_member(user_id:, email:, name:, headers: {})
      params = { user_id: user_id, email: email, name: name }
      post "#{CHANNEL_PHONE_PATH}/add_member", params: params.to_json, headers: headers
      nil
    end

    # Remove a member from Freshcaller.
    #
    # @param user_id [Integer] User ID
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def remove_phone_member(user_id:, headers: {})
      delete "#{CHANNEL_PHONE_PATH}/remove_member",
             params: { user_id: user_id }.to_json, headers: headers
      nil
    end

    # Send call events to Freshcaller.
    #
    # @param body [Hash] Call event payload (payload_type: call_updated|recording_updated|add_ticket|call_notes)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def send_phone_call_events(body:, headers: {})
      post "#{CHANNEL_PHONE_PATH}/call_events", params: body.to_json, headers: headers
      nil
    end

    # Delete Freshcaller account.
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def delete_phone_account(headers: {})
      delete "#{CHANNEL_PHONE_PATH}/delete_account", headers: headers
      nil
    end

    # ════════════════════════════════════════════════════════════════
    #  FRESHDESK
    # ════════════════════════════════════════════════════════════════

    # List Freshdesk ticket conversations.
    #
    # @param ticket_id [Integer] Freshdesk ticket ID
    # @param page [Integer, nil] Page number
    # @param per_page [Integer, nil] Results per page
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def list_freshdesk_conversations(ticket_id:, page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)
      get "#{CHANNEL_PATH}/freshdesk/tickets/#{ticket_id}/freshdesk-conversations",
          params: query_params, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  FRESHCHANNEL / VIRTUAL AGENT
    # ════════════════════════════════════════════════════════════════

    # Trigger Freshchannel sync (Virtual Agent).
    #
    # @param body [Hash] Sync payload (see FreshchannelSync schema)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def sync_freshchannel(body:, headers: {})
      post "#{CHANNEL_PATH}/freshchannel/sync", params: body.to_json, headers: headers
      nil
    end

    # ════════════════════════════════════════════════════════════════
    #  CHANNEL AGENTS
    # ════════════════════════════════════════════════════════════════

    # List agents via channel API.
    #
    # @param page [Integer, nil] Page number
    # @param per_page [Integer, nil] Results per page
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body with agents array
    def list_channel_agents(page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)
      get "#{CHANNEL_PATH}/agents", params: query_params, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  CHAT (FRESHCHAT)
    # ════════════════════════════════════════════════════════════════

    # Get Freshchat signup status.
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def get_chat_signup_status(headers: {})
      get "#{CHANNEL_PATH}/chat/settings/signup-status", headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  INFRASTRUCTURE ALERT PROCESSOR
    # ════════════════════════════════════════════════════════════════

    # Post an infrastructure alert.
    #
    # @param body [Hash] Alert payload (message: { type:, subject: })
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def receive_infra_alert(body:, headers: {})
      post "#{CHANNEL_PATH}/infra-alert-processor/receive-alert",
           params: body.to_json, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  SOFTWARE CHANNEL
    # ════════════════════════════════════════════════════════════════

    # Delete software records by config ID.
    #
    # @param config_id [String] Software config ID
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil]
    def delete_software_config(config_id:, headers: {})
      delete "#{CHANNEL_PATH}/applications/config/#{config_id}", headers: headers
      nil
    end

    # ════════════════════════════════════════════════════════════════
    #  CREDENTIALS
    # ════════════════════════════════════════════════════════════════

    # Get a channel credential.
    #
    # @param id [Integer] Credential ID
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def get_channel_credential(id:, headers: {})
      get "#{CHANNEL_BASE_PATH}/credentials/#{id}", headers: headers
      parse_response_body
    end

    # Get workspace-scoped credentials.
    #
    # @param workspace_id [Integer] Workspace ID
    # @param id [Integer] Credential ID
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def get_channel_workspace_credential(workspace_id:, id:, headers: {})
      get "#{CHANNEL_INTERNAL_PATH}/ws/#{workspace_id}/credentials/#{id}", headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  TICKET FORM FIELDS
    # ════════════════════════════════════════════════════════════════

    # List ticket form fields for a workspace via channel API.
    #
    # @param workspace_id [Integer] Workspace ID
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def list_channel_ticket_form_fields(workspace_id:, headers: {})
      get "#{CHANNEL_INTERNAL_PATH}/ws/#{workspace_id}/ticket-form-fields", headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════════════════════
    #  CENTRAL PAYLOAD CALLBACK
    # ════════════════════════════════════════════════════════════════

    # Trigger a central payload callback.
    #
    # @param mod [String] Module name (e.g., 'ticket', 'change')
    # @param id [Integer] Resource ID
    # @param body [Hash] Callback payload
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def central_payload_callback(mod:, id:, body:, headers: {})
      post "#{CHANNEL_INTERNAL_PATH}/central-payload/callback/#{mod}/#{id}",
           params: body.to_json, headers: headers
      parse_response_body
    end
  end
end
