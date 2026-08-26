# frozen_string_literal: true

module IntelligentAssignment
  # Module for integrating Intelligent Assignment with Workflow execution
  # Handles storing/checking IA intent via Redis when blocking nodes pause workflow
  #
  # Blocking Node Behavior:
  # - Approval (blocking): Triggers IA on first save
  # - Approval (non-blocking): Triggers IA after all workflows complete
  # - Timer: Triggers IA on first save (before waiting for timer callback)
  # - Web Request/Orchestration: Stores Redis on first save, triggers IA ONLY on resumption
  #
  # This module is included in:
  # - Workflow::ProcessExecution
  # - Workflow::WorkflowExecutor
  # - Workflow::Scheduled::BaseExecutor
  # - Workflow::ExecutionWorkerMethods
  module WorkflowIntegration
    # Check if IRP is enabled and entity is a ticket
    def ia_enabled_for_entity?(evaluate_on)
      Account.current.itsm_irp_group_trigger? &&
        Account.current.route_iq_enabled? &&
        evaluate_on&.is_a?(Helpdesk::Ticket)
    end

    # Check if blocking event is web request or orchestration (NOT timer or approval)
    # Timer nodes should trigger IRP immediately, not wait for callback
    def web_or_orch_blocking_event?(evaluate_on)
      event = evaluate_on.web_orch_event
      return false if event.blank?

      # Only delay IRP for web request and orchestration nodes
      event.webrequest_event? || event.orchestration_event?
    end

    # Store IA intent in Redis ONLY for web/orch (NOT for approval or timer)
    def store_ia_pending_in_redis(args, evaluate_on)
      return unless ia_trigger_present?(args, evaluate_on)

      redis_key = ia_pending_redis_key(evaluate_on)
      $redis_others.setex(redis_key, 7.days.to_i, '1')
    rescue => e
      Rails.logger.error("[IA] Failed to store IA intent: #{e.message}")
      NewRelic::Agent.notice_error(e)
    end

    # Enqueue IA worker if conditions met
    def enqueue_ia_worker_if_needed(args, evaluate_on, user)
      return unless ia_trigger_present?(args, evaluate_on)

      Workflow::IntelligentAssignmentEnqueuer.new(entity: evaluate_on, user: user).call
    rescue => e
      Rails.logger.error("[IA] Failed to enqueue IA worker: #{e.message}")
      NewRelic::Agent.notice_error(e)
    end

    # Enqueue IA after resumption
    def enqueue_ia_after_resumption(evaluate_on, wf_event_id, user)
      return unless should_trigger_ia_after_resumption?(evaluate_on, wf_event_id)

      Workflow::IntelligentAssignmentEnqueuer.new(entity: evaluate_on, user: user).call
    rescue => e
      Rails.logger.error("[IA] Failed to enqueue IA after resumption: #{e.message}")
      NewRelic::Agent.notice_error(e)
    end

    private

    # Check if IA trigger is present (from user action or workflow)
    def ia_trigger_present?(args, evaluate_on)
      args[:ia_trigger] || group_changed_by_workflow?(evaluate_on)
    end

    # Check if group was changed by workflow
    def group_changed_by_workflow?(evaluate_on)
      evaluate_on.saved_change_to_group_id? &&
        evaluate_on.group&.intelligent_assignment_enabled?
    end

    # Check if IA should trigger after resumption
    def should_trigger_ia_after_resumption?(evaluate_on, wf_event_id)
      # Trigger if EITHER: Redis key exists OR group changed during resumption
      group_changed_by_workflow?(evaluate_on) || check_and_clear_ia_pending(evaluate_on, wf_event_id)
    rescue => e
      Rails.logger.error("[IA] Error checking IA resumption: #{e.message}")
      false
    end

    # Check Redis for IA pending flag and clear it
    def check_and_clear_ia_pending(evaluate_on, wf_event_id)
      return false if wf_event_id.blank?

      redis_key = ia_pending_redis_key(evaluate_on, wf_event_id)
      value = $redis_others.get(redis_key)
      return false if value.blank?

      $redis_others.del(redis_key)
      true
    rescue => e
      Rails.logger.error("[IA] Redis error: #{e.message}")
      false
    end

    # Generate Redis key for IA pending flag
    def ia_pending_redis_key(evaluate_on, wf_event_id = nil)
      event_id = wf_event_id || Current.wf_locked
      "ia_pending:#{evaluate_on.account_id}:#{evaluate_on.id}:#{event_id}"
    end
  end
end
