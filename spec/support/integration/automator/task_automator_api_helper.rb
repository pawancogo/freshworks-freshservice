# frozen_string_literal: true

# rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming
require_relative '../base_api_helper'

# Task Automator API Helper
#
# Provides helper methods for task automator (workflow) admin API operations
# used in request specs (type: :request). Task automators require task_parent_id
# (e.g. 1 = ticket, 2 = problem, 3 = change, 4 = release).
#
# Admin Base Path: /ws/:workspace_id/admin/task_automators
#
# Usage:
#   task_workflow_builder(workspace_id: 1, name: 'ola_wf', task_parent_id: 1, headers: headers)
#     .on_event(ola_violated_event)
#     .then_action(set_status_action)
#     .publish!

module Integration
  module Automator
    class TaskWorkflowBuilder
      DEFAULT_NODE_LABEL = 'Action'

      def initialize(workspace_id:, name:, headers:, context:, task_parent_id:)
        @workspace_id = workspace_id
        @name = name
        @headers = headers
        @context = context
        @task_parent_id = task_parent_id
        @event_data = nil
        @node_data = nil
        @node_label = nil
      end

      def on_event(event_data)
        @event_data = event_data
        self
      end

      def with_condition(condition_data)
        @condition_data = condition_data
        self
      end

      def then_action(node_data)
        @node_data = node_data
        @node_label = DEFAULT_NODE_LABEL
        self
      end

      def publish!
        @context.create_and_publish_task_automator!(
          workspace_id: @workspace_id,
          name: @name,
          task_parent_id: @task_parent_id,
          event_data: @event_data,
          condition_data: @condition_data,
          node_data: @node_data,
          node_label: @node_label,
          headers: @headers
        )
      end
    end

    module TaskAutomatorApiHelper
      include BaseApiHelper

      def task_workflow_builder(workspace_id:, name:, headers:, task_parent_id:)
        TaskWorkflowBuilder.new(
          workspace_id: workspace_id,
          name: name,
          headers: headers,
          context: self,
          task_parent_id: task_parent_id
        )
      end

      def task_automators_path(workspace_id)
        "/ws/#{workspace_id}/admin/task_automators"
      end

      def create_task_workflow(workspace_id:, name:, description: '', task_parent_id:, headers: {})
        post task_automators_path(workspace_id),
             params: { name: name, description: description, task_parent_id: task_parent_id },
             headers: headers
        parse_response_body
      end

      def add_task_workflow_event(workspace_id:, workflow_id:, token:, data:,
                                  label: 'Task OLA is violated', wf_node: 1, col: 1, row: 1,
                                  headers: {})
        put "#{task_automators_path(workspace_id)}/#{workflow_id}/event",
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

      def add_task_workflow_condition(workspace_id:, workflow_id:, token:, data:,
                                      label: 'Condition', wf_node: 20_001, col: 2, row: 1,
                                      stage_id: 1, prev_node_id: 1, headers: {})
        add_task_workflow_node(
          workspace_id: workspace_id, workflow_id: workflow_id, token: token, data: data,
          label: label, wf_node: wf_node, col: col, row: row,
          stage_id: stage_id, prev_node_id: prev_node_id, headers: headers
        )
      end

      def add_task_workflow_node(workspace_id:, workflow_id:, token:, data:,
                                 label:, wf_node: 40_001, col: 2, row: 1,
                                 stage_id: 1, prev_node_id: 1, prev_node_condition: nil, headers: {})
        params = {
          label: label,
          wf_node: wf_node,
          c: col,
          r: row,
          token: token,
          data: data.to_json,
          stage_id: stage_id,
          'prev_node[id]': prev_node_id
        }
        params['prev_node[condition]'] = prev_node_condition unless prev_node_condition.nil?
        put "#{task_automators_path(workspace_id)}/#{workflow_id}/node",
            params: params,
            headers: headers
        parse_response_body
      end

      def activate_task_workflow(workspace_id:, workflow_id:, token:, headers: {})
        put "#{task_automators_path(workspace_id)}/#{workflow_id}/publish",
            params: { token: token },
            headers: headers
        parse_response_body
      end

      def create_and_publish_task_automator!(workspace_id:, name:, task_parent_id:, event_data:, node_data:,
                                             node_label:, condition_data: nil, headers: {})
        workflow_id, token = init_workflow_with_event!(
          workspace_id: workspace_id, name: name, task_parent_id: task_parent_id,
          event_data: event_data, headers: headers
        )
        token, prev_node_id, prev_condition, col = apply_condition_node(
          condition_data: condition_data, workspace_id: workspace_id,
          workflow_id: workflow_id, token: token, headers: headers
        )
        add_task_workflow_node(
          workspace_id: workspace_id, workflow_id: workflow_id,
          token: token, data: node_data, label: node_label,
          col: col, prev_node_id: prev_node_id, prev_node_condition: prev_condition, headers: headers
        )
        token = parse_response_body!(expected_statuses: [200], resource_name: 'task_automator_node')['token']
        activate_task_workflow(workspace_id: workspace_id, workflow_id: workflow_id, token: token, headers: headers)
        parse_response_body!(expected_statuses: [200], resource_name: 'task_automator_publish')
        workflow_id
      end

      private

      def init_workflow_with_event!(workspace_id:, name:, task_parent_id:, event_data:, headers:)
        create_task_workflow(workspace_id: workspace_id, name: name, task_parent_id: task_parent_id, headers: headers)
        create_json = parse_response_body!(expected_statuses: [200], resource_name: 'task_automator')
        workflow_id = create_json['item']['id']
        token = create_json['token']
        add_task_workflow_event(workspace_id: workspace_id, workflow_id: workflow_id,
                                token: token, data: event_data, headers: headers)
        event_json = parse_response_body!(expected_statuses: [200], resource_name: 'task_automator_event')
        [workflow_id, event_json['token']]
      end

      def apply_condition_node(condition_data:, workspace_id:, workflow_id:, token:, headers:)
        return [token, 1, nil, 2] unless condition_data

        add_task_workflow_node(
          workspace_id: workspace_id, workflow_id: workflow_id, token: token,
          data: condition_data, label: 'Condition', wf_node: 20_001,
          col: 2, prev_node_id: 1, headers: headers
        )
        cond_json = parse_response_body!(expected_statuses: [200], resource_name: 'task_automator_condition')
        [cond_json['token'], 20_001, 1, 3]
      end
    end
  end
end
# rubocop:enable Zeitwerk/Naming
