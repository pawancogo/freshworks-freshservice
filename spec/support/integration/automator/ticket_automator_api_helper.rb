# frozen_string_literal: true

# rubocop:disable Zeitwerk/Naming
require_relative '../base_api_helper'

# Ticket Automator API Helper
#
# Provides helper methods for ticket automator (workflow) admin API operations
# used in request specs (type: :request). These endpoints manage the lifecycle
# of ticket automators: creation, event/action configuration, and publishing.
#
# Admin Base Path: /ws/:workspace_id/admin/ticket_automators
#
# Endpoint categories covered:
#
#   ── Admin UI API ──
#   Core CRUD      - create automator
#   Event Config   - add trigger event to automator
#   Action Nodes   - add action nodes to automator
#   Publishing     - publish automator to make it active
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Ticket Automators', type: :request do
#     include Integration::Automator::TicketAutomatorApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'creates and publishes an automator' do
#       create_ticket_workflow(workspace_id: 1, name: 'My Rule', headers: headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end
#
#   # Builder pattern for readable workflow setup:
#   event = { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }] }
#   action = { target: 'ticket', actions: [{ name: 'priority', value: '1' }] }
#   workflow_id = ticket_workflow_builder(workspace_id: 1, name: 'test_wf', headers: headers)
#     .on_event(event)
#     .then_action(action)
#     .publish!

module Integration
  module Automator
    # Fluent builder for defining and publishing a ticket workflow in one expression.
    class TicketWorkflowBuilder
      DEFAULT_NODE_LABEL = 'Action'

      def initialize(workspace_id:, name:, headers:, context:)
        @workspace_id = workspace_id
        @name = name
        @headers = headers
        @context = context
        @event_data = nil
        @node_data = nil
        @node_label = nil
      end

      # Set the trigger event (performer and events payload).
      # @param event_data [Hash] Must include :performer and :events (e.g. { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }] })
      def on_event(event_data)
        @event_data = event_data
        self
      end

      # Set the action node (target and actions payload). Uses an internal default label.
      # @param node_data [Hash] Must include :target and :actions (e.g. { target: 'ticket', actions: [{ name: 'priority', value: '1' }] })
      def then_action(node_data)
        @node_data = node_data
        @node_label = DEFAULT_NODE_LABEL
        self
      end

      # Build and publish the workflow; returns workflow_id. Raises if any step fails.
      def publish!
        @context.create_and_publish_ticket_automator!(
          workspace_id: @workspace_id,
          name: @name,
          event_data: @event_data,
          node_data: @node_data,
          node_label: @node_label,
          headers: @headers
        )
      end
    end

    module TicketAutomatorApiHelper
      include BaseApiHelper

      # Return a builder for defining a ticket workflow (chain .on_event, .then_action, etc., then .publish!).
      def ticket_workflow_builder(workspace_id:, name:, headers:)
        TicketWorkflowBuilder.new(workspace_id: workspace_id, name: name, headers: headers, context: self)
      end

      # @param workspace_id [Integer, String] Display ID of the workspace
      # @return [String] Base path for ticket automator admin endpoints
      def ticket_automators_path(workspace_id)
        "/ws/#{workspace_id}/admin/ticket_automators"
      end

      # Create a new ticket automator (workflow).
      #
      # @param workspace_id [Integer, String] Display ID of the workspace
      # @param name [String] Name of the automator
      # @param description [String] Description of the automator
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [Hash, nil] Parsed JSON response body
      def create_ticket_workflow(workspace_id:, name:, description: '', headers: {})
        post ticket_automators_path(workspace_id),
             params: { name: name, description: description },
             headers: headers
        parse_response_body
      end

      # Add a trigger event to a ticket automator.
      #
      # @param workspace_id [Integer, String] Display ID of the workspace
      # @param workflow_id [Integer] ID of the automator
      # @param token [String] CSRF/version token from the previous response
      # @param data [Hash] Event configuration (performer, events)
      # @param label [String] Human-readable label for the event
      # @param wf_node [Integer] Workflow node identifier (default: 1)
      # @param col [Integer] Column position in the workflow graph (default: 1)
      # @param row [Integer] Row position in the workflow graph (default: 1)
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [Hash, nil] Parsed JSON response body
      def add_ticket_workflow_event(workspace_id:, workflow_id:, token:, data:,
                                   label: 'Ticket is raised', wf_node: 1, col: 1, row: 1,
                                   headers: {})
        put "#{ticket_automators_path(workspace_id)}/#{workflow_id}/event",
            params: {
              label: label,
              wf_node: wf_node,
              c: col,
              r: row,
              token: token,
              data: data.to_json
            },
            headers: headers
        parse_response_body
      end

      # Add an action node to a ticket automator.
      #
      # @param workspace_id [Integer, String] Display ID of the workspace
      # @param workflow_id [Integer] ID of the automator
      # @param token [String] CSRF/version token from the previous response
      # @param data [Hash] Action configuration (target, actions)
      # @param label [String] Human-readable label for the action node
      # @param wf_node [Integer] Workflow node identifier (default: 40_001)
      # @param col [Integer] Column position in the workflow graph (default: 2)
      # @param row [Integer] Row position in the workflow graph (default: 1)
      # @param stage_id [Integer] Stage identifier (default: 1)
      # @param prev_node_id [Integer] Previous node ID for linking (default: 1)
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [Hash, nil] Parsed JSON response body
      def add_ticket_workflow_node(workspace_id:, workflow_id:, token:, data:,
                                  label:, wf_node: 40_001, col: 2, row: 1,
                                  stage_id: 1, prev_node_id: 1, headers: {})
        put "#{ticket_automators_path(workspace_id)}/#{workflow_id}/node",
            params: {
              label: label,
              wf_node: wf_node,
              c: col,
              r: row,
              token: token,
              data: data.to_json,
              stage_id: stage_id,
              'prev_node[id]': prev_node_id
            },
            headers: headers
        parse_response_body
      end

      # Publish a ticket automator to make it active.
      #
      # @param workspace_id [Integer, String] Display ID of the workspace
      # @param workflow_id [Integer] ID of the automator
      # @param token [String] CSRF/version token from the previous response
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [Hash, nil] Parsed JSON response body
      def activate(workspace_id:, workflow_id:, token:, headers: {})
        put "#{ticket_automators_path(workspace_id)}/#{workflow_id}/publish",
            params: { token: token },
            headers: headers
        parse_response_body
      end

      # Convenience: create, configure, and publish a ticket automator in one call.
      # Returns the workflow_id of the published automator.
      #
      # @param workspace_id [Integer, String] Display ID of the workspace
      # @param name [String] Name of the automator
      # @param event_data [Hash] Event trigger configuration
      # @param node_data [Hash] Action node configuration
      # @param node_label [String] Human-readable label for the action node
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [Integer] The workflow ID of the published automator
      # @raise [RuntimeError] If any step fails
      def create_and_publish_ticket_automator!(workspace_id:, name:, event_data:, node_data:,
                                               node_label:, headers: {})
        create_ticket_workflow(workspace_id: workspace_id, name: name, headers: headers)
        create_json = parse_response_body!(expected_statuses: [200], resource_name: 'ticket_automator')
        workflow_id = create_json['item']['id']
        token = create_json['token']

        add_ticket_workflow_event(
          workspace_id: workspace_id, workflow_id: workflow_id,
          token: token, data: event_data, headers: headers
        )
        event_json = parse_response_body!(expected_statuses: [200], resource_name: 'ticket_automator_event')
        token = event_json['token']

        add_ticket_workflow_node(
          workspace_id: workspace_id, workflow_id: workflow_id,
          token: token, data: node_data, label: node_label, headers: headers
        )
        node_json = parse_response_body!(expected_statuses: [200], resource_name: 'ticket_automator_node')
        token = node_json['token']

        activate(
          workspace_id: workspace_id, workflow_id: workflow_id,
          token: token, headers: headers
        )
        parse_response_body!(expected_statuses: [200], resource_name: 'ticket_automator_publish')

        workflow_id
      end
    end
  end
end
# rubocop:enable Zeitwerk/Naming
