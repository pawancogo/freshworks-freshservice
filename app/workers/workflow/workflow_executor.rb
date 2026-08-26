# frozen_string_literal: true

module Workflow
  class WorkflowExecutor
    include Workflow::QueueWorkflow
    include Va::Util
    include ChangeWorkflowUtilMethods
    include Va::TaskWfExecutionUtil
    include Workflow::FunctionalDataUtil
    include IntelligentAssignment::WorkflowIntegration

    def initialize(args)
      log_execution_start(args)
      @account = ActsAsTenant.current_tenant
      @evaluate_on = ActiveRecord::Base.const_get(args[:mod_class]).find(args[:mod_id])
      @user = find_workflow_user(args[:user_id])
      @system_trigger = args[:system_trigger]
      @current_events = args[:current_events].symbolize_keys
      @current_transaction = args[:current_transaction]
      @args = args
      @rules_matched = false
    end

    def execute
      return unless can_process_workflow?
      setup_thread_context
      execute_workflow_logic
      handle_post_workflow_actions(@args)
    rescue => e
      handle_workflow_error(e)
    ensure
      cleanup_thread_context
    end

    private

    def can_process_workflow?
      can_process = user_can_trigger_workflow? || external_trigger_allowed?
      log_workflow_trigger_decision(can_process)
      can_process
    end

    def user_can_trigger_workflow?
      @user.present? && (is_ticket_create?(@args) || !@user.system_user?)
    end

    def external_trigger_allowed?
      @args[:system_event] || @args[:from_discovery] || @args[:wf_for_system_actions] || system_triggered?
    end

    def setup_thread_context
      setup_system_trigger_context if system_triggered?
      setup_observer_context
      setup_workflow_context
      set_current_entity
    end

    def setup_system_trigger_context
      unset_wf_event_trigger_ids(nil)
      @wf_trigger_event = []
    end

    def setup_observer_context
      Thread.current[:observer_doer_id] = @user.try(:id)
      Thread.current[:"va_action_#{@evaluate_on.id}_#{@account.id}"] = true
      Thread.current[:workflow_trigger_events] = @current_events
    end

    def setup_workflow_context
      return unless system_workflow_enabled?

      Thread.current[:observer_type] = RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]
    end

    def system_workflow_enabled?
      Account.current.system_trigger_workflow_enabled? && (@system_trigger || !@user&.system_user?)
    end

    def execute_workflow_logic
      if can_trigger_workflows_for_event?
        execute_matching_workflows
      else
        resume_waiting_workflow
      end
    end

    def can_trigger_workflows_for_event?
      !(@evaluate_on.wf_event_id && @evaluate_on.workflow_event) || allow_wfs_to_execute_for_other_events?
    end

    def execute_matching_workflows
      Rails.logger.info('Entity not waiting for any event. Executing workflows matching the event for entity')

      setup_workflow_triggers
      return if workflow_execution_limit_reached?

      process_global_and_local_workflows
      @trigger_approval_callback = true
    end

    def setup_workflow_triggers
      @wf_trigger_event ||= @args[:wf_event_trigger_ids]
      @wf_trigger_events = @wf_trigger_event.dup || []
    end

    def workflow_execution_limit_reached?
      execution_limit = get_workflow_execution_limit
      Rails.logger.info("Limit of number_of_wf_executions_on_parent_entity: #{execution_limit}")

      if @wf_trigger_event.present? && @wf_trigger_event.size > execution_limit
        is_ticket_create?(@args) && @account.workflow_feature_enabled? && auto_reply
        Rails.logger.info('Limit of wf_event_trigger_ids reached hence exiting.')
        return true
      end
      false
    end

    def get_workflow_execution_limit
      result = BaseRedis.get_key(
        Itil::RedisKeys::NUMBER_OF_WORKFLOW_EXECUTIONS_ON_PARENT_ENTITY %
        { account_id: Account.current.id }
      )
      result.present? ? result.to_i : 20
    end

    def process_global_and_local_workflows
      event_trigger_action(@account.global_workspace_from_cache)
      set_workspace_events if @evaluate_on.workspace_id_changed?
      event_trigger_action(@evaluate_on.workspace) unless @evaluate_on.blocked?
    end

    def resuming_workflow_required?
      fetch_job_id_for_approval
      subflow_node_id = @evaluate_on.instance_variable_get(:@subflow_node_id)
      if Account.current.er_wf_execution_job_id? && subflow_node_id
        node = Workflow::WorkflowNode.find_by(id: subflow_node_id, account_id: Account.current.id)
        if node.nil? || node.workflow.deleted?
          clear_context_for_deleted_parent_workflow(@evaluate_on, node)
          Rails.logger.info("Subflow node not found or workflow deleted for node_id: #{subflow_node_id}. Proceeding execution for other matching events")
          @evaluate_on.remove_instance_variable(:@subflow_node_id)
          return false
        end
      end
      true
    end

    def resume_waiting_workflow
      execute_matching_workflows and return unless resuming_workflow_required?
      event = @evaluate_on.workflow_event
      return unless event && event.event_matched?(@user, @evaluate_on, @current_events)

      setup_workflow_resumption
      log_workflow_resumption
      cleanup_workflow_context

      eval_on = resume_workflow_after_callback(event, @evaluate_on, @user, event.workflow)
      @rules_matched = system_changes_present?(eval_on)
      @trigger_approval_callback = false
    end

    def setup_workflow_resumption
      Current.wf_process_id ||= SecureRandom.uuid
      Current.wf_jid = fetch_job_id_for_approval
      Thread.current[:approval_node_resumption] = true
      @evaluate_on.instance_variable_set(:@approval_node_resumption, true)
    end

    def log_workflow_resumption
      Rails.logger.info(
        "Resuming the workflow execution for module - #{@evaluate_on.inspect} " \
        "and blocking event is #{@evaluate_on.wf_event_id} and #{@evaluate_on.workflow_event.inspect}"
      )
    end

    def cleanup_workflow_context
      return unless Account.current.wf_seamless_exe?

      delete_event_context(
        EVENT_CONTEXT_FILE_NAME % {
          wf_jid: Current.wf_jid,
          workflow_id: @evaluate_on.workflow_event.workflow_id
        }
      )
    end

    def handle_post_workflow_actions(args)
      send_auto_reply_if_needed(args)
      save_workflow_results if @rules_matched
      log_any_errors

      if ia_enabled_for_entity?(@evaluate_on)
        # Timer triggers IRP immediately (like approval), only web/orch delay until callback
        if web_or_orch_blocking_event?(@evaluate_on)
          store_ia_pending_in_redis(args, @evaluate_on)
        else
          enqueue_ia_worker_if_needed(args, @evaluate_on, @user)
        end
      end

      enqueue_ml_suggestions_if_needed(args)
    end

    def send_auto_reply_if_needed(args)
      auto_reply if is_ticket_create?(args) && @account.workflow_feature_enabled?
    end

    def save_workflow_results
      @error_obj = nil
      clear_approval_status_if_set(@evaluate_on)
      construct_approval_meta(@evaluate_on, @trigger_approval_callback, 'PROCESS_EXECUTION')

      if @evaluate_on.is_a?(Itil::ItTask)
        save_task(@evaluate_on)
      else
        invoke_bulk_approval_group_creation(@evaluate_on, Current.wf_jid) if @evaluate_on.save
      end

      print_execution_count(:process_execution)
    end

    def log_any_errors
      errors = @error_obj&.errors || @evaluate_on.errors
      return unless errors.any?

      Rails.logger.error("Error at evaluate on save - #{errors.messages}")
      NewRelic::Agent.notice_error(Workflow::Exceptions::Common::CustomRollback.new("Error at evaluate on save - #{errors.messages}"))
    end

    def enqueue_ml_suggestions_if_needed(args)
      Helpdesk::MlTicketFieldSuggester.enqueue(@evaluate_on) if is_ticket_create?(args)
    end

    # Helper methods

    def find_workflow_user(user_id)
      @account.all_users.where(deleted: false, blocked: false).find_by(id: user_id)
    end

    def log_execution_start(args)
      Rails.logger.info 'PROCESS_EXECUTION_NEW'
      Rails.logger.info(
        "Process Execution Args - #{args.inspect} acc_id: #{Account.current.id} " \
        "wf_process_id: #{Current.wf_process_id} wf_jid: #{Current.wf_jid}"
      )
    end

    def log_workflow_trigger_decision(can_process)
      Rails.logger.info(
        "Workflow trigger args - account_id #{@account.id} evaluate_on - #{@args[:mod_id]} " \
        "user - #{@user&.id} system_trigger - #{@system_trigger} - can process - #{can_process}"
      )
    end

    def handle_workflow_error(error)
      error_msg = format_error_message(error)
      log_workflow_error(error)
      report_error_to_newrelic(error, error_msg) unless error.class.name.start_with?('Workflow::Exceptions::')
    end

    def format_error_message(error)
      "#{error}\nMessage - #{error.message}\nBacktrace -\n#{error.backtrace[0...10].join("\n")}"
    end

    def log_workflow_error(error)
      Rails.logger.info("workflow execution exception account_id: #{@account.try(:id)} evaluate_on: #{@evaluate_on.try(:id)} message: #{error.message}")
      Rails.logger.info("workflow execution exception account_id: #{@account.try(:id)} evaluate_on: #{@evaluate_on.try(:id)} backtrace: #{error.backtrace}")
    end

    def report_error_to_newrelic(error, error_msg)
      NewRelic::Agent.notice_error(Workflow::Exceptions::Base::UnexpectedError.new("Error while executing workflow | act_em: - #{error.message} | act_ec: - #{error.class}"))
    end

    def cleanup_thread_context
      Thread.current[:"va_action_#{@evaluate_on&.id}_#{@account&.id}"] = nil
      Thread.current[:workflow_trigger_events] = nil
      unset_wf_event_trigger_ids(nil)
      Thread.current[:workspace_evaluate_on] = nil
      Thread.current[:observer_type] = nil
      Thread.current[:approval_node_resumption] = nil
      Thread.current[:observer_doer_id] = nil
      Thread.current[:is_workflow_triggered_approval] = nil
      RequestStore.store[:wf_associated_journey_hash] = nil
    end

    def allow_wfs_to_execute_for_other_events?
      return false if waiting_event_occurred?
      return true if @evaluate_on.workflow_event.approval_event? && @evaluate_on.non_blocking_approval_enabled?
      false
    end

    def waiting_event_occurred?
      @evaluate_on.workflow_event.validate_events?(@user, @evaluate_on, @current_events)
    end
  end
end
