# frozen_string_literal: true
module Workflow
  class PassThroughService
    ACTION_TRACKING_NODE_TYPES = [:action, :orchestration, :webrequest, :timer]
    include Workflow::CommonMethods::Base
    attr_reader :flow_root, :workflow, :evaluate_on, :doer, :context_manager

    def initialize(flow_root:, workflow:, evaluate_on:, doer: nil)
      @flow_root = flow_root # event/fragment
      @workflow = workflow
      @evaluate_on = evaluate_on
      @doer = doer
      @current_node = nil
      @action_executed = false
    end

    def execute
      log_infos('starting')

      context_manager.send(:clear_wf_event_id_if_resuming)
      set_action_executed_flag

      @current_node = get_current_node
      unless @current_node
        log_infos('Current node is nil, Returning')
        context_manager.send(:collect_action_changes)
        return evaluate_on
      end

      curr_node_type = node_type(@current_node)
      log_infos('Triggering before call')
      context_manager.before_call

      log_infos('Triggering Node Execution')
      execute_workflow_nodes(curr_node_type)

      set_action_executed_flag
      log_infos('Triggering After call')
      context_manager.after_call
      evaluate_on
    rescue Workflow::Exceptions::Subflow::SubflowDataMismatch => e
      log_infos('data_mismatch_post_processing')
      handle_exception(e)
    rescue Workflow::Exceptions::Loop::InvalidCollectionError => e
      evaluate_on.instance_variable_set(:@workflow_meta, nil)
      evaluate_on.instance_variable_set(:@loop_block_meta, nil)
      handle_exception(e)
    rescue => e
      ::Utils::TaggedLogger.info("message = Fatal error in PassThroughService#execute, evaluate_on: #{evaluate_on&.inspect}, error: #{e.inspect}", self.class.name, sout: 1 )
      NewRelic::Agent.notice_error(e)
      context_manager.send(:handle_default_context)
      raise e
    end

    private

    def handle_exception(exception)
      evaluate_on.instance_variable_set(:@parent_trigger_event_context, nil)
      context_manager.after_call
      @action_executed = true
      set_action_executed_flag
      evaluate_on
    end

    def execute_other_node(curr_node_type)
      executor = Workflow::Executors::NodeExecutorFactory.get_executor(curr_node_type).new(
        {
          current_node: @current_node,
          evaluate_on: evaluate_on,
          workflow: workflow,
          doer: doer,
          flow_root: flow_root,
          context_manager: context_manager
        }
      )
      flow_root.instance_variable_set(:@current_node, @current_node)
      _evaluate_on, @current_node = executor.call
      @action_executed = true if ACTION_TRACKING_NODE_TYPES.include?(curr_node_type)
      clear_current_event_if_needed if ACTION_TRACKING_NODE_TYPES.include?(curr_node_type)
    end

    def get_current_node
      special_node? ? special_next_node : next_node(flow_root.wf_node)
    end

    def handle_event_node
      @next_event = workflow.events.find_by(wf_node: @current_node.to_i) # TODO: change events to more generic to handle fragment events
      context_manager.instance_variable_set(:@next_event, @next_event)
      set_wf_event
      @action_executed = true
    end

    def set_wf_event
      evaluate_on.wf_event_id = @next_event.try(:id) unless non_blocking_event?(@next_event)
    end

    def clear_current_event_if_needed
      evaluate_on.wf_event_id = nil if @current_node.nil? && !non_blocking_event?(flow_root) && evaluate_on.wf_event_id.eql?(flow_root.id)
    end

    def non_blocking_event?(event = flow_root)
      return true if should_not_wait_for_approval_event?(event)
      approval_type = event.approval_event? && evaluate_on.is_a?(Helpdesk::Ticket) && evaluate_on.incident?
      Workflow::WfBase::SPECIAL_NODE_TYPES_BY_VALUE.reject { |k, _v| k == 'approval' }.value?(event.event_type) || approval_type
    end

    # If NonBlocking feature is enabled,
    #    If Parallel Approval feature is enabled, wf_event_id is not set
    #    If Parallel Approval feature is disabled, wf_event_id is set
    # If NonBlocking feature is disabled,
    #    If Parallel Approval feature is enabled then,
    #      If Approvers are available then wf_event_id is set
    #      If Approvers are not available then wf_event_id not set
    #    If Parallel Approval feature is disabled then wf_event_id is set
    def should_not_wait_for_approval_event?(event)
      return false unless event.approval_event?
      return true if evaluate_on.non_blocking_approval_enabled? && Account.current.parallel_approvals?
      return true if !evaluate_on.non_blocking_approval_enabled? && Account.current.parallel_approvals? && evaluate_on.workflow_approval_info.blank?
      false
    end

    def set_action_executed_flag
      action_executed = (@action_executed || evaluate_on.wf_event_id_changed? || evaluate_on.instance_variable_get(:@has_subflow_changes) || evaluate_on.instance_variable_get(:@has_loop_changes))
      evaluate_on.instance_variable_set('@wf_action_executed', action_executed)
    end

    def node_type(node)
      Workflow::WORKFLOW_CONSTANTS.each do |key, val_range|
        return key if val_range.cover? node.to_i
      end
    end

    def special_node?
      invisible?
    end

    def next_node(current_node)
      flow_root.flow[current_node]
    end

    def invisible?
      flow_root.additional_config.present? && flow_root.additional_config[:visible] == 0
    end

    def log_infos(message)
      ::Utils::TaggedLogger.info(message, self.class.name, workflow.id, flow_root.id, @current_node, evaluate_on.id, sdt: true)
    end

    def special_next_node
      # Special events have additional_config with two key-value pairs:
      # - "type": indicates the special event type (e.g., "approval_status")
      # - "visible": 0 indicates the event is invisible
      #
      # In special event flows, the next node contains multiple key-value pairs
      # representing different paths (approval, rejection, etc.)
      #
      # The next node is chosen based on the evaluate_on's field value
      # (e.g., "approval_status" for approval events)
      hsh = flow_root.flow[flow_root.wf_node]
      special_type = flow_root.additional_config[:type]
      field = Workflow::WfBase::SPECIAL_NODE_TYPES_BY_FIELD_NAME[special_type]
      if Workflow::WorkflowNode::HIDDEN_EVENT_NODES.include?(field.to_sym)
        next_node = hsh
      else
        value = flow_root.get_approval_status(evaluate_on, field)
        return if field == :approval_status && !value.in?(Itil::Approval::APPROVED_OR_REJECTED)
      end
      next_node = hsh[value.to_i] unless value.nil?
      next_node.nil? && !non_blocking_event? && evaluate_on.wf_event_id = nil
      next_node
    end
  end
end
