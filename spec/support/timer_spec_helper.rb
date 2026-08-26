# frozen_string_literal: true

module TimerSpecHelper
  def mock_kairos_success
    allow(KairosWrapper).to receive(:enque_job).and_return(true)
  end

  def mock_kairos_failure
    allow(KairosWrapper).to receive(:enque_job).and_raise(StandardError)
  end

  def mock_kairos_exception(error_message = 'Kairos service unavailable')
    allow(KairosWrapper).to receive(:enque_job).and_raise(StandardError.new(error_message))
  end

  def mock_kairos_timeout
    allow(KairosWrapper).to receive(:enque_job).and_raise(Timeout::Error.new('Request timeout'))
  end

  def simulate_timer_callback(workflow, ticket, hidden_event, timer_node)
    callback_args = {
      account_id: @account.id,
      mod_id: ticket.id,
      mod_human_display_id: ticket.human_display_id,
      mod_class: ticket.class.name,
      workflow_id: workflow.id,
      workflow_ws_id: workflow.workspace_id,
      workflow_mod_type: workflow.module_type,
      event_id: hidden_event.id,
      node_id: timer_node.id,
      node_type: :timer,
      wf_event_trigger_ids: Current.wf_event_trigger_ids&.to_json,
      observer_doer_id: @user.id,
      observer_type: 'User',
      to_invoke: 'execute_timer_workflow',
      wf_process_id: Current.wf_process_id || SecureRandom.uuid,
      wf_jid: Current.wf_jid || SecureRandom.hex(12),
      time_delay: timer_node.data[:time][:value],
      time_delay_format: Va::TimerNode::TIME_FORMAT.key(timer_node.data[:time][:format]),
      central_log_job_id: SecureRandom.uuid
    }
    Workflow::ScheduleEventExecution.new.perform(callback_args)
  end

  def set_timer_limit(limit)
    timer_limit_key = Itil::RedisKeys::WF_TIMER_LIMIT % {account_id: Account.current.id}
    $redis_others.set(timer_limit_key, limit)
  end

  def set_timer_execution_limit(limit)
    exec_limit_key = Itil::RedisKeys::TIMER_EXE_LIMIT % {account_id: Account.current.id}
    $redis_others.set(exec_limit_key, limit)
  end

  def clear_timer_limits
    timer_limit_key = Itil::RedisKeys::WF_TIMER_LIMIT % {account_id: Account.current.id}
    exec_limit_key = Itil::RedisKeys::TIMER_EXE_LIMIT % {account_id: Account.current.id}
    $redis_others.del(timer_limit_key)
    $redis_others.del(exec_limit_key)
  end

  def setup_timer_mocks
    mock_kairos_success
  end

  def setup_timer_context
    Current.wf_process_id = SecureRandom.uuid
    Current.wf_jid = SecureRandom.hex(12)
  end

  def cleanup_timer_context
    Current.wf_process_id = nil
    Current.wf_jid = nil
    Current.wf_event_trigger_ids = nil
    Thread.current[:observer_doer_id] = nil
    Thread.current[:observer_type] = nil
    Thread.current[:timer_node_resumption] = nil
  end
end
