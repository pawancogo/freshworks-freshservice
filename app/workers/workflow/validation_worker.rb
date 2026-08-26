# frozen_string_literal: true
module Workflow
  class ValidationWorker < BaseWorker
    sidekiq_options queue: :random_jobs

    # rubocop:disable all
    def perform(params)
      Rails.logger.debug "ValidationWorker triggered with params: #{params.inspect}, Account ID: #{Account.current.id}"
      # Extract parameters from hash
      workflow_id = params[:workflow_id] || params['workflow_id']
      parent_workflow_id = params[:parent_workflow_id]
      enqueued_at_updated_at = params[:enqueued_at_updated_at] || params['enqueued_at_updated_at']

      unless workflow_id
        Rails.logger.error 'ValidationWorker: No workflow_id provided'
        return
      end

      workflow = Account.current.workflows.find_by(id: workflow_id)
      unless workflow
        Rails.logger.warn "ValidationWorker: Workflow #{workflow_id} not found or deleted"
        return
      end

      if parent_workflow_id.present?
        validate_cloned_workflow(workflow, parent_workflow_id, enqueued_at_updated_at)
      else
        # Get all wf_node IDs and flow nodes from workflow in a single pass
        data = get_all_wf_nodes_and_flow_nodes(workflow)
        all_wf_nodes = data[:all_wf_nodes]
        all_flow_nodes = data[:all_flow_nodes]

        validate_additional_config_corruption(workflow, all_wf_nodes, all_flow_nodes)
        validate_flow_corruption(workflow, all_wf_nodes)
      end
    rescue => e
      Rails.logger.error "ValidationWorker: Error processing workflow #{params} - #{e.message}\n#{e.backtrace.join("\n")}"
    end
    # rubocop:enable all

    private

    def get_all_wf_nodes_and_flow_nodes(workflow)
      event_wf_nodes = workflow.events.pluck(:wf_node)
      node_wf_nodes = []
      flow_nodes = []

      workflow.events.includes(:nodes).find_each(batch_size: 25) do |event|
        node_wf_nodes.concat(event.nodes.map(&:wf_node))
        flow = event.flow || {}
        flow_nodes.concat(extract_wf_nodes_from_flow(flow))
      end

      {
        all_wf_nodes: (event_wf_nodes + node_wf_nodes).uniq,
        all_flow_nodes: flow_nodes.uniq
      }
    end

    def validate_additional_config_corruption(workflow, all_wf_nodes, all_flow_nodes)
      additional_config_wf_nodes = workflow.additional_config.keys.select { |k| k.is_a?(Integer) }

      # Get hidden event wf_nodes to exclude from validation
      hidden_event_wf_nodes = get_hidden_event_wf_nodes(workflow)

      # Ensure count of nodes referenced in flows matches additional_config (excluding hidden events)
      validate_flow_vs_additional_config(workflow, additional_config_wf_nodes, all_flow_nodes, hidden_event_wf_nodes)
      # Ignore hidden event wf_nodes from 2..10000 while comparing against additional_config.
      non_event_wf_nodes = all_wf_nodes.reject { |n| n.to_i.between?(2, 10_000) && hidden_event_wf_nodes.include?(n) }

      # orphan = nodes (excluding hidden events in 2..10000 range) present in workflow but not in additional_config
      orphan_wf_nodes = non_event_wf_nodes - additional_config_wf_nodes
      # Fixed logic: missing = nodes in additional_config but not in workflow
      missing_wf_nodes = additional_config_wf_nodes - all_wf_nodes

      issues = []

      if orphan_wf_nodes.any?
        issues << {
          type: :orphan_nodes_additional_config,
          message: "Missing additional_config entries for nodes: #{orphan_wf_nodes.join(', ')}"
        }
      end

      if missing_wf_nodes.any?
        issues << {
          type: :corrupted_additional_config_missing_nodes,
          message: "additional_config has entries for non-existent nodes: #{missing_wf_nodes.join(', ')}"
        }
      end

      log_issues(issues, %w[[WORKFLOW_VALIDATION] [ADDITIONAL_CONFIG_CORRUPTION]], workflow)
    end

    def validate_flow_corruption(workflow, all_wf_nodes)
      issues = []

      workflow.events.find_each(batch_size: 25) do |event|
        flow = event.flow || {}

        # Extract all wf_node IDs from flow (keys + values, excluding condition values like 0, 1)
        flow_wf_nodes = extract_wf_nodes_from_flow(flow)

        # Check for flow wf_nodes that don't correspond to any actual node
        invalid_flow_wf_nodes = flow_wf_nodes - all_wf_nodes

        if invalid_flow_wf_nodes.any?
          issues << {
            type: :corrupted_flow,
            message: "Event id #{event.id} wf_node #{event.wf_node} has flow keys that do not correspond to any node: #{invalid_flow_wf_nodes.join(', ')}"
          }
        end
      end

      log_issues(issues, %w[[WORKFLOW_VALIDATION] [FLOW_CORRUPTION]], workflow)
    end

    def extract_wf_nodes_from_flow(flow)
      wf_nodes = []
      flow.each do |key, value|
        # Add the key (source wf_node ID)
        wf_nodes << key
        # Add the value (target wf_node ID)
        if value.is_a?(Hash)
          # For conditional flows: extract only the values, not the condition keys (0, 1)
          wf_nodes.concat(value.values.select { |v| v.is_a?(Integer) })
        elsif value.is_a?(Integer)
          # For direct flows
          wf_nodes << value
        end
      end

      wf_nodes.uniq
    end

    # Returns an array of wf_node IDs for events that are hidden (invisible or special hidden event types)
    def get_hidden_event_wf_nodes(workflow)
      hidden_wf_nodes = []

      workflow.events.find_each(batch_size: 25) do |event|
        next unless event_hidden?(event)
        hidden_wf_nodes << event.wf_node
      end

      hidden_wf_nodes
    end

    # Checks if an event is hidden based on visible flag or event type
    def event_hidden?(event)
      additional_config = event.additional_config || {}

      # Parse JSON if it's a string (happens when using update_column)
      additional_config = JSON.parse(additional_config) rescue {} if additional_config.is_a?(String)

      # Handle both symbol and string keys (JSON may store as strings)
      visible_value = additional_config[:visible] || additional_config['visible']
      return true if visible_value == 0

      # Check if event type is in HIDDEN_EVENT_NODES
      event_type = additional_config[:type] || additional_config['type']
      return false unless event_type

      field_name = Workflow::WfBase::SPECIAL_NODE_TYPES_BY_FIELD_NAME[event_type]
      return false unless field_name

      Workflow::WorkflowNode::HIDDEN_EVENT_NODES.include?(field_name.to_sym)
    end

    # Compares wf_node ids referenced in event flows vs additional_config keys,
    # excluding hidden event ids in the 2..10_000 range. Logs a mismatch, if any.
    def validate_flow_vs_additional_config(workflow, additional_config_wf_nodes, all_flow_nodes, hidden_event_wf_nodes = [])
      filtered_flow_nodes = all_flow_nodes.reject { |n| n.to_i.between?(2, 10_000) && hidden_event_wf_nodes.include?(n) }
      filtered_additional_config_nodes = additional_config_wf_nodes.reject { |n| n.to_i.between?(2, 10_000) && hidden_event_wf_nodes.include?(n) }

      return if filtered_flow_nodes.size == filtered_additional_config_nodes.size

      flow_only = (filtered_flow_nodes - filtered_additional_config_nodes)
      config_only = (filtered_additional_config_nodes - filtered_flow_nodes)
      log_issues(
        [{
           type: :flow_additional_config_node_count_mismatch,
           message: "Flow nodes count #{filtered_flow_nodes.size} != additional_config nodes count #{filtered_additional_config_nodes.size}. Flow-only: #{flow_only.sort.join(', ')}, AdditionalConfig-only: #{config_only.sort.join(', ')}"
         }],
        %w[[WORKFLOW_VALIDATION] [ADDITIONAL_CONFIG_CORRUPTION]],
        workflow
      )
    end

    # rubocop:disable all
    def validate_cloned_workflow(cloned_wf, parent_workflow_id, enqueued_at_updated_at = nil)
      # Skip validation if clone has been modified since job was enqueued
      if enqueued_at_updated_at.present?
        current_updated_at = cloned_wf.updated_at.to_i
        if current_updated_at != enqueued_at_updated_at.to_i
          Rails.logger.info "Skipping clone validation - workflow #{cloned_wf.id} was modified after job was enqueued (enqueued_at: #{Time.at(enqueued_at_updated_at)}, current: #{cloned_wf.updated_at})"
          return
        end
      else
        return
      end

      original_wf = Account.current.workflows.find_by(id: parent_workflow_id)
      return unless original_wf

      issues = []

      if cloned_wf.events.count != original_wf.events.count
        issues << {
          type: :clone_event_count_mismatch,
          message: "Event count mismatch: expected #{original_wf.events.count}, got #{cloned_wf.events.count}"
        }
      end

      if cloned_wf.nodes.count != original_wf.nodes.count
        issues << {
          type: :clone_node_count_mismatch,
          message: "Node count mismatch: expected #{original_wf.nodes.count}, got #{cloned_wf.nodes.count}"
        }
      end

      # Check that cloned workflow has same additional_config structure
      cloned_config_keys = cloned_wf.additional_config.keys.select { |k| k.is_a?(Integer) }
      original_config_keys = original_wf.additional_config.keys.select { |k| k.is_a?(Integer) }

      if cloned_config_keys.sort != original_config_keys.sort
        issues << {
          type: :clone_additional_config_mismatch,
          message: "Additional config keys mismatch: expected #{original_config_keys.sort}, got #{cloned_config_keys.sort}"
        }
      end

      # Check that cloned workflow has same flow structure
      cloned_flows = cloned_wf.events.map { |e| e.flow.keys }.flatten.uniq.sort
      original_flows = original_wf.events.map { |e| e.flow.keys }.flatten.uniq.sort

      if cloned_flows != original_flows
        issues << {
          type: :clone_flow_mismatch,
          message: "Flow structure mismatch: expected #{original_flows}, got #{cloned_flows}"
        }
      end

      log_issues(issues, %w[[WORKFLOW_VALIDATION] [CLONE_ISSUE]], cloned_wf)
    end
    # rubocop:enable all

    def log_issues(issues, tags, workflow)
      return unless issues.any?
      Rails.logger.tagged(*tags) do
        issues.each do |issue|
          Rails.logger.error "  - #{issue[:type]}: #{issue[:message]}, Workflow ID: #{workflow.id}, Account ID: #{Account.current.id}"
        end
      end
    end
  end
end
