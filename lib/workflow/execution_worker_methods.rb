# frozen_string_literal: true

module Workflow::ExecutionWorkerMethods
  class WorkflowExecutionError < StandardError; end

  include Workflow::FunctionalDataUtil
  include Va::Util
  include Workflow::QueueWorkflow
  include Concerns::WorkflowNodeLogging
  include IntelligentAssignment::WorkflowIntegration

  PERMITTED_KEYS = %w[user current_transaction current_events system_trigger matched_workflows ws_changed].freeze
  def fetch_params(file_key)
    callback_content = JSON.load(CloudAdapter::Storage.read(file_key, S3_CONFIG[:bucket]))
    callback_content['data']
  end

  # rubocop:disable Metrics/AbcSize
  def execute_special_event(data_param, response, event_response, node_type, wf_trigger_event)
    meta_data = data_param['metadata']
    node_id = meta_data['node_id']
    mod = meta_data['source_type']
    event_id = meta_data['next_event_id']
    Thread.current[:observer_doer_id] = meta_data['observer_doer_id']
    Thread.current[:observer_type] = meta_data['observer_type']
    Thread.current[:timer_node_resumption] = meta_data['timer_node_resumption']
    Thread.current[:approval_node_resumption] = meta_data['approval_node_resumption']
    Thread.current[:skip_next_iteration] = meta_data['skip_next_iteration']
    set_wf_event_trigger_ids(wf_trigger_event)
    Rails.logger.info("wf_trigger_event #{wf_trigger_event}")
    workflow = Account.current.workflows.find_by(id: meta_data['workflow_id'])
    node_obj = workflow.nodes.find_by(id: node_id)
    evaluate_on = mod.constantize.find_by(display_id: meta_data['source'], account_id: Account.current.id)
    Rails.logger.info("WORKFLOW::EXECUTIONWORKER:: hidden event before event processing - #{evaluate_on&.wf_event_id} and account_id: #{Account.current.id}")
    raise WorkflowExecutionError, "evaluate_on is not present for account_id: #{Account.current.id}" if evaluate_on.nil?
    evaluate_on.wf_event_id = nil if event_id.eql?(evaluate_on.wf_event_id)
    evaluate_on.instance_variable_set(:@subflow_node_id, meta_data['subflow_node_id'])
    evaluate_on.instance_variable_set(:@loop_node_id, meta_data['loop_node_id'])
    evaluate_on.instance_variable_set(:@current_iteration, meta_data['current_iteration'])
    evaluate_on.instance_variable_set(:@total_iteration, meta_data['total_iteration'])
    evaluate_on.instance_variable_set(:@next_iteration, meta_data['next_iteration'])
    Thread.current[:"va_action_#{evaluate_on.id}_#{Account.current.id}"] = true if evaluate_on.present?
    event = workflow.events.find_by(id: event_id) if event_id.present?
    workflow_log = Workflow::Log.new
    if Account.current.er_wf_execution_job_id?
      job_id = execution_job_tracker(evaluate_on, workflow.id, { tracker_method: :execute_special_event }).load_job_id
    else
      job_id = load_job_id(evaluate_on, workflow.id)
    end
    workflow_log.set_central_properties(meta_data, workflow.module_type, workflow.name, node_obj.label, node_id, response, job_id, evaluate_on.human_display_id, node_type.to_s, workflow.workspace_id)
    Rails.logger.info "Before Calling push_to_central_v2 on workflow_log..."
    begin
      workflow_log.send(:push_to_central_v2)
    rescue => push_to_central_v2_exception
      log_push_to_central_error(push_to_central_v2_exception)
    end
    Rails.logger.info("Execution of special node - workflow event id :: #{event&.id} and account_id: #{Account.current.id}")
    Rails.logger.info("Execution of special node - Event is :: #{event.inspect}")
    is_global_workflow = workflow.workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    return if Account.current.er_wf_execution_job_id? && event.blank?

    args = {
      event: event,
      workflow: workflow,
      evaluate_on: evaluate_on,
      node_type: node_type,
      node_obj: node_obj,
      data_param: data_param,
      job_id: job_id
    }
    store_node_context_for_event(args)
    # remove below return block after when cleaning up er_wf_execution_job_id flag
    return unless event.present? || (Account.current.wf_seamless_exe? && is_global_workflow)
    event&.triggered_event = event_response
    Thread.current[:wf_path] = meta_data['wf_path']
    Thread.current[:ev_jid] = meta_data['ev_jid']
    log_node_execution(node_type: "#{node_type}_callback", evaluate_on: evaluate_on, workflow: workflow, wf_node: nil, event_id: event_id)
    post_callback_execution(evaluate_on, event, is_global_workflow, workflow)
  rescue => e
    Rails.logger.error("Error in execute_special_event: #{e.message}\n#{e.backtrace.join("\n")}")
    NewRelic::Agent.notice_error(e, {description: "Error while resuming execute_special_event for account id - #{Account.current.id}\nError Message - #{e.message}"})
  ensure
    Thread.current[:"va_action_#{evaluate_on.id}_#{Account.current.id}"] = nil if evaluate_on.present?
    Thread.current[:observer_doer_id] = nil
    Thread.current[:observer_type] = nil
    Thread.current[:timer_node_resumption] = nil
    Thread.current[:approval_node_resumption] = nil
  end

  def post_callback_execution(evaluate_on, event, is_global_workflow, workflow = nil)
    doer = Account.current.all_users.where(deleted: false, blocked: false).find_by(id: Thread.current[:observer_doer_id])
    if Account.current.wf_seamless_exe?
      begin
        workflow_id = resolve_workflow_id(workflow.id, evaluate_on)
        evaluate_on = resume_workflow_after_callback(event, evaluate_on, doer, workflow)
        if (Thread.current[:timer_node_resumption] || Thread.current[:approval_node_resumption] || (Account.current.er_wf_execution_job_id? && workflow.scheduled?)) && !evaluate_on.try(:blocked?)
          # timer / approval resumption / scheduled workflow flow should not pickup next set of workflows
          Rails.logger.info 'Leaf node of Timer / Approval resumption flow attained'
          save_evaluate_on(evaluate_on) if evaluate_on.present?
          return
        end

        current_wf_data = load_event_context(workflow_id) unless evaluate_on.try(:blocked?)
        current_wf_data = current_wf_data&.select { |key, _| PERMITTED_KEYS.include?(key) }
        evaluate_on = execute_untriggred_workflows(current_wf_data, evaluate_on, is_global_workflow) if current_wf_data.present? && evaluate_on.present?
        Rails.logger.info("WORKFLOW::EXECUTIONWORKER:: hidden event after event processing - #{evaluate_on&.wf_event_id} and account_id: #{Account.current.id}")
        if evaluate_on.present?
          clear_approval_status_if_set(@evaluate_on)
          save_meta_infos(evaluate_on, workflow)
          save_evaluate_on(evaluate_on)

          # Trigger IRP after web/orch resumption - Redis check ensures no duplicate for timer/approval
          enqueue_ia_after_resumption(evaluate_on, event&.id, doer) if ia_enabled_for_entity?(evaluate_on)

          # structured logging for analysing how many successful executions happens if wf_seamless_exe flag is enabled
          FsLogger.workflow({ a: Account.current.id, msg: 'success', eid: evaluate_on.id, st: 200 }.to_json) if evaluate_on.errors.blank?
        end
        print_execution_count(:special_event)
      rescue => e
        # structured logging for analysing how many erroneous executions happens if wf_seamless_exe flag is enabled
        Rails.logger.info "Exception #{e.message}"
        Rails.logger.info "Exception #{e.backtrace}"
        FsLogger.workflow({ a: Account.current.id, msg: e.message, eid: evaluate_on.try(:id), st: 500 }.to_json)
      end
    else
      evaluate_on = event.safe_send(:pass_through, evaluate_on, doer)
      clear_approval_status_if_set(@evaluate_on)
      save_meta_infos(evaluate_on, workflow)
      save_evaluate_on(evaluate_on) if system_changes_present?(evaluate_on)

      # Trigger IRP after web/orch resumption, Redis key was set in initial workflow run, needs to be checked on resumption
      enqueue_ia_after_resumption(evaluate_on, event&.id, doer) if ia_enabled_for_entity?(evaluate_on)

      print_execution_count(:special_event)
    end
  end

  def save_meta_infos(evaluate_on, workflow, data_mismatch_exception = false)
    trigger_callback = !(Thread.current[:timer_node_resumption] || Thread.current[:approval_node_resumption]) # any thread variable is true, callback is not needed (!true -> false)
    trigger_callback = false if data_mismatch_exception
    trigger_callback = true if evaluate_on.instance_variable_get(:@next_iteration) && !Thread.current[:skip_next_iteration]
    @evaluate_on ||= evaluate_on
    evaluate_on_obj = @evaluate_on.is_a?(Itil::ItTask) ? @evaluate_on.taskable : @evaluate_on
    return unless [Helpdesk::Ticket, Itil::Change].include?(evaluate_on_obj.class)

    construct_approval_meta(@evaluate_on, trigger_callback, 'EXECUTION_WORKER_METHODS')
  end

  def log_push_to_central_error(push_to_central_v2_exception)
    Rails.logger.error("Failed to execute push_to_central_v2 on workflow_log. Error: #{push_to_central_v2_exception&.message}\nBacktrace:\n#{push_to_central_v2_exception&.backtrace}")
    NewRelic::Agent.notice_error(push_to_central_v2_exception, {description: "push_to_central_v2 execution failed for Account ID: #{Account.current.id}\nError Message - #{push_to_central_v2_exception&.message}"})
  end

  def store_node_context_for_event(args)
    if Account.current.er_subflows? && args[:workflow].subflow?
      jid_args = { tracker_method: :post_callback_store_node_context }
      context_manager = Workflow::Factories::ContextManagerFactory.create(
        flow_root: args[:event],
        workflow: args[:workflow],
        evaluate_on: args[:evaluate_on],
        execution_job_id: get_execution_job_id(args[:evaluate_on], args[:workflow].id, jid_args)
      )
      context_manager.store_node_context(args[:evaluate_on], args[:node_type], args[:node_obj].data[:label_id], args[:node_obj].wf_node.to_s, args[:data_param]['output'])
    elsif Account.current.er_wf_loop_node? && args[:workflow].loop_block?
      jid_args = { tracker_method: :post_callback_store_node_context }
      klass = Workflow::Factories::ContextManagerFactory.get_manager(args[:workflow].workflow_type)
      context_manager = klass.new(
        flow_root: args[:event],
        workflow: args[:workflow],
        evaluate_on: args[:evaluate_on],
        execution_job_id: get_execution_job_id(args[:evaluate_on], args[:workflow].id, jid_args)
      )
      context_manager.load_loop_context
      context_manager.store_node_context(args[:evaluate_on], args[:node_type], args[:node_obj].data[:label_id], args[:node_obj].wf_node.to_s, args[:data_param]['output'])
    else
      args[:event]&.instance_variable_set(:@execution_job_id, args[:job_id])
      Rails.logger.info("WORKFLOW::EXECUTIONWORKER::execution_job_id #{args[:event]&.instance_variable_get(:@execution_job_id)}")
      args[:event]&.store_node_context(args[:evaluate_on], args[:node_type], args[:node_obj].data[:label_id], args[:node_obj].wf_node.to_s, args[:data_param]['output'])
    end
  end

  # rubocop:enable Metrics/AbcSize
end
