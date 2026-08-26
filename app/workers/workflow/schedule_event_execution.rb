# frozen_string_literal: true

class Workflow::ScheduleEventExecution < BaseWorker
  include Workflow::FunctionalDataUtil
  include Va::Util
  include Va::TimerNode
  include Concerns::WorkflowNodeLogging

  sidekiq_options queue: :workflow, retry: 0

  def perform(args)
    begin
      Rails.logger.info "Workflow::ScheduleEventExecution Args - #{args.inspect} wf_process_id - #{Current.wf_process_id} wf_jid - #{Current.wf_jid}"
      return unless args[:mod_id].present? && args[:workflow_id].present? && args[:event_id].present?
      set_wf_event_trigger_ids(args[:wf_event_trigger_ids])
      set_args(args)
      fetch_workflow(args[:workflow_id])
      fetch_node(args[:node_id])
      fetch_evaluate_on(args)
      @evaluate_on.instance_variable_set(:@subflow_node_id, args[:subflow_node_id])
      @evaluate_on.instance_variable_set(:@loop_node_id, args[:loop_node_id])
      @evaluate_on.instance_variable_set(:@current_iteration, args[:current_iteration])
      @evaluate_on.instance_variable_set(:@total_iteration, args[:total_iteration])
      Rails.logger.info "Resuming the workflow execution after timer node pause for module - #{@evaluate_on.inspect}"
      Thread.current[:observer_doer_id] = args[:observer_doer_id]
      Thread.current[:observer_type] = args[:observer_type]
      Thread.current[:"va_action_#{@evaluate_on.id}_#{Account.current.id}"] = true if @evaluate_on.present?
      Thread.current[:timer_node_resumption] = true
      execute_workflow(args[:workflow_id], args[:event_id])
    rescue Workflow::Exceptions::ScheduledWorkflow::StaleError => ex
      Rails.logger.info("#{ex.message} acc_id - #{Account.current.id}")
      NewRelic::Agent.notice_error(ex)
    rescue => e
      # :nocov:
      log_node_error(:timer_callback, @evaluate_on, @workflow, nil, event_id: args[:event_id])
      NewRelic::Agent.notice_error(e)
      # :nocov:
      Rails.logger.info "Workflow::ScheduleEventExecution : workflow id: #{args[:workflow_id]} evaluate_on id: #{args[:mod_id]}. Message: #{e&.message}, Backtrace: #{e&.backtrace}"
    ensure
      Thread.current[:observer_doer_id] = nil
      Thread.current[:observer_type] = nil
      Thread.current[:timer_node_resumption] = nil
      Thread.current[:"va_action_#{@evaluate_on.id}_#{Account.current.id}"] = nil if @evaluate_on.present?
    end
  end

  def fetch_evaluate_on(args)
    @evaluate_on = ActiveRecord::Base.const_get(args[:mod_class]).find_by(id: args[:mod_id], account_id: Account.current.id)&.from_non_archived_ws
    raise Workflow::Exceptions::ScheduledWorkflow::StaleError.new("Evaluate_on with id: #{args[:mod_id]} not present", details: {error_type: :evaluate_on_not_found}) if @evaluate_on.blank?
  end

  def fetch_workflow(workflow_id)
    @workflow = Account.current.workflows.find_by(id: workflow_id)
    raise Workflow::Exceptions::ScheduledWorkflow::StaleError.new("Workflow with id: #{workflow_id} not present", details: {error_type: :workflow_not_found}) if @workflow.blank?
    return if @workflow.active? || @workflow.archive?
    raise Workflow::Exceptions::ScheduledWorkflow::StaleError.new("Workflow with id: #{workflow_id} has been deactivated in waiting period", details: {error_type: :workflow_deactivated_waiting_period})
  end

  def execute_workflow(workflow_id, event_id)
    workflow_event = @workflow.events.find_by(id: event_id)
    raise Workflow::Exceptions::ScheduledWorkflow::StaleError.new("Workflow event with id: #{event_id} not present", details: {error_type: :workflow_event_not_found}) if workflow_event.blank?
    workflow_event.triggered_event = { ticket_action: :schedule }
    push_logs
    doer = Account.current.all_users.where(deleted: false,blocked: false).find_by(id: Thread.current[:observer_doer_id])

    log_node_execution(node_type: :timer_callback, evaluate_on: @evaluate_on, workflow: @workflow, wf_node: @node.wf_node, event_id: event_id)

    @evaluate_on = resume_workflow_after_callback(workflow_event, @evaluate_on, doer, @workflow)
    # pass_through will return evaluate_on only the actions are executed
    initiate_evaluate_on_save
  end

  def set_args(args)
    @args = args
  end

  def initiate_evaluate_on_save
    clear_approval_status_if_set(@evaluate_on)
    trigger_callback = false
    trigger_callback = true if @evaluate_on.instance_variable_get(:@next_iteration) && !Thread.current[:skip_next_iteration]
    construct_approval_meta(@evaluate_on, trigger_callback, 'TIMER_RESUMPTION')
    save_evaluate_on(@evaluate_on) if system_changes_present?(@evaluate_on)
    print_execution_count(:special_event)
  end

  def fetch_node(node_id)
    @node = @workflow.nodes.find_by(id: node_id) if @workflow.present?
    # todo: raise Exception - FS-252838
    raise Workflow::Exceptions::ScheduledWorkflow::StaleError.new("Node with id: #{node_id} not present", details: {error_type: :workflow_node_not_found}) if @node.blank?
  end

  def push_logs(message = nil, status = 'success', status_code = 200)
    message = I18n.t('js_translations.timer_node.execution_logs.wf_resumed', interval: @args[:time_delay], interval_format: @args[:time_delay_format], run_time: Time.now.utc.iso8601) unless message
    output_meta = {status_code: status_code, system_message: message, status: status}
    meta_data = @args.merge({based_on: populate_based_on(@node, @evaluate_on)})
    push_log_to_central(@node, @evaluate_on, meta_data, :timer, output_meta, @args[:central_log_job_id])
  end
end
