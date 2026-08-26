# frozen_string_literal: true

# rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming
require_relative '../base_api_helper'

# Change Automator API Helper
#
# Provides helper methods for change automator (workflow) admin API operations
# used in request specs (type: :request). These endpoints manage the lifecycle
# of change automators: creation, event/action configuration, and publishing.
#
# Admin Base Path: /ws/:workspace_id/admin/change_automators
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
#   RSpec.describe 'Change Automators', type: :request do
#     include Integration::Automator::ChangeAutomatorApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#   # Builder pattern for readable workflow setup:
#   event = { performer: { type: '3' }, events: [{ name: 'change_action', value: 'create' }] }
#   action = { target: 'change', actions: [{ name: 'priority', value: '1' }] }
#   workflow_id = change_workflow_builder(workspace_id: 1, name: 'test_wf', headers: headers)
#     .on_event(event)
#     .then_action(action)
#     .publish!

module Integration
  module Automator
    # Fluent builder for defining and publishing a change workflow in one expression.
    class ChangeWorkflowBuilder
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
      # @param event_data [Hash] Must include :performer and :events
      def on_event(event_data)
        @event_data = event_data
        self
      end

      # Set the action node (target and actions payload). Uses an internal default label.
      # @param node_data [Hash] Must include :target and :actions (e.g. { target: 'change', actions: [{ name: 'priority', value: '1' }] })
      def then_action(node_data)
        @node_data = node_data
        @node_label = DEFAULT_NODE_LABEL
        self
      end

      # Build and publish the workflow; returns workflow_id. Raises if any step fails.
      def publish!
        @context.create_and_publish_change_automator!(
          workspace_id: @workspace_id,
          name: @name,
          event_data: @event_data,
          node_data: @node_data,
          node_label: @node_label,
          headers: @headers
        )
      end
    end

    module ChangeAutomatorApiHelper
      include BaseApiHelper

      # Return a builder for defining a change workflow (chain .on_event, .then_action, etc., then .publish!).
      def change_workflow_builder(workspace_id:, name:, headers:)
        ChangeWorkflowBuilder.new(workspace_id: workspace_id, name: name, headers: headers, context: self)
      end

      # @param workspace_id [Integer, String] Display ID of the workspace
      # @return [String] Base path for change automator admin endpoints
      def change_automators_path(workspace_id)
        "/ws/#{workspace_id}/admin/change_automators"
      end

      # Create a new change automator (workflow).
      def create_change_workflow(workspace_id:, name:, description: '', headers: {})
        post change_automators_path(workspace_id),
             params: { name: name, description: description },
             headers: headers
        parse_response_body
      end

      # Add a trigger event to a change automator.
      def add_change_workflow_event(workspace_id:, workflow_id:, token:, data:,
                                    label: 'Change is created', wf_node: 1, col: 1, row: 1,
                                    headers: {})
        put "#{change_automators_path(workspace_id)}/#{workflow_id}/event",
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

      # Add an action node to a change automator.
      def add_change_workflow_node(workspace_id:, workflow_id:, token:, data:,
                                   label:, wf_node: 40_001, col: 2, row: 1,
                                   stage_id: 1, prev_node_id: 1, headers: {})
        put "#{change_automators_path(workspace_id)}/#{workflow_id}/node",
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

      # Publish a change automator to make it active.
      def activate_change_workflow(workspace_id:, workflow_id:, token:, headers: {})
        put "#{change_automators_path(workspace_id)}/#{workflow_id}/publish",
            params: { token: token },
            headers: headers
        parse_response_body
      end

      # Convenience: create, configure, and publish a change automator in one call.
      # Returns the workflow_id of the published automator.
      def create_and_publish_change_automator!(workspace_id:, name:, event_data:, node_data:,
                                               node_label:, headers: {})
        create_change_workflow(workspace_id: workspace_id, name: name, headers: headers)
        create_json = parse_response_body!(expected_statuses: [200], resource_name: 'change_automator')
        workflow_id = create_json['item']['id']
        token = create_json['token']

        add_change_workflow_event(
          workspace_id: workspace_id, workflow_id: workflow_id,
          token: token, data: event_data, headers: headers
        )
        event_json = parse_response_body!(expected_statuses: [200], resource_name: 'change_automator_event')
        token = event_json['token']

        add_change_workflow_node(
          workspace_id: workspace_id, workflow_id: workflow_id,
          token: token, data: node_data, label: node_label, headers: headers
        )
        node_json = parse_response_body!(expected_statuses: [200], resource_name: 'change_automator_node')
        token = node_json['token']

        activate_change_workflow(
          workspace_id: workspace_id, workflow_id: workflow_id,
          token: token, headers: headers
        )
        parse_response_body!(expected_statuses: [200], resource_name: 'change_automator_publish')

        workflow_id
      end
    end
  end
end
# rubocop:enable Zeitwerk/Naming
