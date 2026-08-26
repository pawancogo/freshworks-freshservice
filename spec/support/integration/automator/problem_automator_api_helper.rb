# frozen_string_literal: true

# rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming
require_relative '../base_api_helper'

# Problem Automator API Helper
#
# Provides helper methods for problem automator (workflow) admin API operations
# used in request specs (type: :request). These endpoints manage the lifecycle
# of problem automators: creation, event/action configuration, and publishing.
#
# Admin Base Path: /ws/:workspace_id/admin/problem_automators
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   problem_workflow_builder(workspace_id: 1, name: 'test_wf', headers: headers)
#     .on_event(event_data)
#     .then_action(node_data)
#     .publish!

module Integration
  module Automator
    # Fluent builder for defining and publishing a problem workflow in one expression.
    class ProblemWorkflowBuilder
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

      def on_event(event_data)
        @event_data = event_data
        self
      end

      def then_action(node_data)
        @node_data = node_data
        @node_label = DEFAULT_NODE_LABEL
        self
      end

      def publish!
        @context.create_and_publish_problem_automator!(
          workspace_id: @workspace_id,
          name: @name,
          event_data: @event_data,
          node_data: @node_data,
          node_label: @node_label,
          headers: @headers
        )
      end
    end

    module ProblemAutomatorApiHelper
      include BaseApiHelper

      def problem_workflow_builder(workspace_id:, name:, headers:)
        ProblemWorkflowBuilder.new(workspace_id: workspace_id, name: name, headers: headers, context: self)
      end

      def problem_automators_path(workspace_id)
        "/ws/#{workspace_id}/admin/problem_automators"
      end

      def create_problem_workflow(workspace_id:, name:, description: '', headers: {})
        post problem_automators_path(workspace_id),
             params: { name: name, description: description },
             headers: headers
        parse_response_body
      end

      def add_problem_workflow_event(workspace_id:, workflow_id:, token:, data:,
                                     label: 'Problem is raised', wf_node: 1, col: 1, row: 1,
                                     headers: {})
        put "#{problem_automators_path(workspace_id)}/#{workflow_id}/event",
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

      def add_problem_workflow_node(workspace_id:, workflow_id:, token:, data:,
                                    label:, wf_node: 40_001, col: 2, row: 1,
                                    stage_id: 1, prev_node_id: 1, headers: {})
        put "#{problem_automators_path(workspace_id)}/#{workflow_id}/node",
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

      def activate_problem_workflow(workspace_id:, workflow_id:, token:, headers: {})
        put "#{problem_automators_path(workspace_id)}/#{workflow_id}/publish",
            params: { token: token },
            headers: headers
        parse_response_body
      end

      def create_and_publish_problem_automator!(workspace_id:, name:, event_data:, node_data:,
                                                node_label:, headers: {})
        create_problem_workflow(workspace_id: workspace_id, name: name, headers: headers)
        create_json = parse_response_body!(expected_statuses: [200], resource_name: 'problem_automator')
        workflow_id = create_json['item']['id']
        token = create_json['token']

        add_problem_workflow_event(
          workspace_id: workspace_id, workflow_id: workflow_id,
          token: token, data: event_data, headers: headers
        )
        event_json = parse_response_body!(expected_statuses: [200], resource_name: 'problem_automator_event')
        token = event_json['token']

        add_problem_workflow_node(
          workspace_id: workspace_id, workflow_id: workflow_id,
          token: token, data: node_data, label: node_label, headers: headers
        )
        node_json = parse_response_body!(expected_statuses: [200], resource_name: 'problem_automator_node')
        token = node_json['token']

        activate_problem_workflow(
          workspace_id: workspace_id, workflow_id: workflow_id,
          token: token, headers: headers
        )
        parse_response_body!(expected_statuses: [200], resource_name: 'problem_automator_publish')

        workflow_id
      end
    end
  end
end
# rubocop:enable Zeitwerk/Naming
