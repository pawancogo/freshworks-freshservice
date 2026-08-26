# frozen_string_literal: true
class Workflow::Scheduled::TicketExecutor < Workflow::Scheduled::BaseExecutor
  include IntelligentAssignment::WorkflowIntegration

  sidekiq_options queue: :scheduled_workflow, retry: 0

  private

  def feature_enabled?(workflow)
    true
  end

  # Override to handle IRP enqueuing for tickets after scheduled workflow execution
  def handle_post_execute_wf_actions(evaluate_on, performer)
    enqueue_ia_worker_if_needed({}, evaluate_on, performer) if ia_enabled_for_entity?(evaluate_on)
  end

  def data_changed?(rec)
    return true if super(rec)
    return rec.schema_less_ticket&.changed? || rec.flexifield&.changed? || rec.multi_select_values&.changed? || rec.additional_data&.changed? || rec.non_filterable_data&.changed? || rec.notes&.any? { |a|a&.changed? } || rec.itil_tasks&.any? { |a|a&.changed? } || rec.tags&.any? { |a|a&.changed? } || rec.subscriptions&.any? { |a|a&.changed? }
  end

  def lookback_range
    now = Time.now.utc
    extended_range_redis_key = Itil::RedisKeys::SCHEDULED_WF_TICKET_1Y_LOOKBACK % { account_id: Account.current.id }
    start_time = BaseRedis.key_exists?(extended_range_redis_key) ? 1.year.ago : 6.months.ago
    start_time..now
  end

  # @overload evaluate_on_list()
  def evaluate_on_list(current_workspace, workflow, offset = 0, limit = MAX_LIMIT)
    scoper(current_workspace, :tickets).not_closed.visible.where(created_at: lookback_range).order(created_at: :desc, id: :desc).offset(offset).limit(limit).distinct
  end

  def table_name(module_id)
    'helpdesk_tickets'
  end
end
