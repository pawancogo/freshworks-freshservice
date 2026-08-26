# frozen_string_literal: true
module Workflow::Scheduled::ExecutionMethods
  TASKABLE_TYPES = {
    1 => 'Helpdesk::Ticket',
    2 => 'Itil::Problem',
    3 => 'Itil::Change',
    4 => 'Itil::Release'
  }

  TABLE_NAME_BY_MODULE = {
    Workflow::WF_MODULES_LIST['ticket']     => 'helpdesk_tickets',
    Workflow::WF_MODULES_LIST['problem']    => 'itil_problems',
    Workflow::WF_MODULES_LIST['change']     => 'itil_changes',
    Workflow::WF_MODULES_LIST['release']    => 'itil_releases',
    Workflow::WF_MODULES_LIST['configitem'] => 'cmdb_config_items',
    Workflow::WF_MODULES_LIST['ittask']     => 'itil_tasks',
    Workflow::WF_MODULES_LIST['applicationuser'] => 'cmdb_application_users'
  }

  BATCH_SIZE = 300
  MAX_LIMIT = 10000

  # TODO - To be removed
  def log_message(message, level = Logger::INFO)
    Rails.logger.info(message) if level == Logger::INFO
    Rails.logger.error(message) if level == Logger::ERROR
  end


  def set_thread_context(evaluate_on)
    Thread.current[:observer_doer_id] = @performer.try(:id)
    Thread.current[va_action_key(evaluate_on)] = true
    Thread.current[:workspace_evaluate_on] = evaluate_on
    Thread.current[:ev_jid] = SecureRandom.uuid
  end

  def clear_thread_context(evaluate_on)
    Thread.current[:observer_doer_id] = nil
    Thread.current[va_action_key(evaluate_on)] = nil
    Thread.current[:workspace_evaluate_on] = nil
    Thread.current[:ev_jid] = nil
  end

  def va_action_key(evaluate_on)
    "va_action_#{evaluate_on.id}_#{Account.current.id}".to_sym
  end
end
