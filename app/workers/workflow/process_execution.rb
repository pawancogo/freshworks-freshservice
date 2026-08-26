# frozen_string_literal: true

module Workflow
  class ProcessExecution < BaseWorker
    include Workflow::QueueWorkflow
    include Va::Util
    include ChangeWorkflowUtilMethods
    include Va::TaskWfExecutionUtil
    include IntelligentAssignment::WorkflowIntegration
    sidekiq_options queue: :workflow, retry: 0, backtrace: 10

    # Worker starts here :)
    def perform(args)
      if ::Current::PartnerMigration.partner_migration_enabled?
        Rails.logger.info("Skipping workflow execution for partner migration #{args.inspect} account_id: #{Account.current.id} wf_process_id: #{Current.wf_process_id} wf_jid: #{Current.wf_jid}")
        return
      end
      return Workflow::WorkflowExecutor.new(args).execute if Account.current.er_subflows?

      begin
        ### Instantiation starts here #####
        Rails.logger.info "Process Execution Args - #{args.inspect}  acc_id: #{Account.current.id} wf_process_id: #{Current.wf_process_id} wf_jid: #{Current.wf_jid}"
        @account = ActsAsTenant.current_tenant
        @evaluate_on = ActiveRecord::Base.const_get(args[:mod_class]).find args[:mod_id]
        @user = @account.all_users.where(deleted: false, blocked: false).find_by(id: args[:user_id])
        @system_trigger = args[:system_trigger]

        # return in case user not present or if user is system and event is not ticket create and allow
        # if it is from discovery, since discovery will not set any user.
        # Use :wf_for_system_actions to perform wf execution for system performed actions.
        # Use :system_event to perform wf execution for system events based workflow configurations.
        can_process = (@user.present? && (is_ticket_create?(args) || !@user.system_user?)) || args[:from_discovery] || args[:wf_for_system_actions] || system_triggered? || args[:system_event]
        Rails.logger.info("Workflow trigger args - account_id #{@account.id} evaluate_on - #{args[:mod_id]} user - #{@user&.id} system_trigger - #{@system_trigger} - can process - #{can_process}")
        return unless can_process
        @current_events = args[:current_events].symbolize_keys
        @current_transaction = args[:current_transaction]
        Thread.current[:workflow_trigger_events] = @current_events

        # unset wf_event_trigger_ids to trigger system workflows to execute n actions.
        if system_triggered?
          unset_wf_event_trigger_ids(nil)
          @wf_trigger_event = []
        end

        Thread.current[:observer_doer_id] = @user.try(:id) # in case of ticket creation through non login pages
        Thread.current[:"va_action_#{@evaluate_on.id}_#{@account.id}"] = true # avoid duplicate activity in case of note addition through workflow

        # Added check not to support system trigger for alert, if supported in future kindly remove the check.
        Thread.current[:observer_type] = RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows] if Account.current.system_trigger_workflow_enabled? && (@system_trigger || !@user&.system_user?)
        @rules_matched = false
        set_current_entity # to match workspace specific custom field events.
        ### Instantiation ends here #####

        # To check if an entity is waiting for another event/approval.
        # If an entity is waiting for an event, and if the waiting event shouldn't block other events, then execute all matching workflows for the current event.
        # At the same time, if an matching event occurs for which the entity is waiting, execute only the matching workflow.
        if !(@evaluate_on.wf_event_id && @evaluate_on.workflow_event) || allow_wfs_to_execute_for_other_events?
          Rails.logger.info("Entity not waiting for any event. Executing workflows matching the event for entity")
          @wf_trigger_event ||= args[:wf_event_trigger_ids]
          # Assume there are 25 workflows matching ticket_created event. A new ticket (T1) is created and 20 workflows have executed on it.
          # On the 21st workflow, via webrequest node, a new ticket (T2) is created.
          # Now the workflows that are run on the ticket (T1), will not run on the newly created ticket (T2)
          # If the number of workflows that are run on the parent ticket is X (X is a arbitrary number. default value is 20) then no workflows will be run on the newly created ticket.
          # this is done to avoid performance issues
          number_of_wf_executions_on_parent_entity = BaseRedis.get_key(Itil::RedisKeys::NUMBER_OF_WORKFLOW_EXECUTIONS_ON_PARENT_ENTITY % {account_id: Account.current.id})&.to_i || 20
          Rails.logger.info("Limit of number_of_wf_executions_on_parent_entity: #{number_of_wf_executions_on_parent_entity}")

          if @wf_trigger_event.present? && @wf_trigger_event.size > number_of_wf_executions_on_parent_entity
            is_ticket_create?(args) && @account.workflow_feature_enabled? && auto_reply
            Rails.logger.info('Limit of wf_event_trigger_ids reached hence exiting.')
            return
          end

          @wf_trigger_events = @wf_trigger_event.dup || []
          event_trigger_action(@account.global_workspace_from_cache) # fetching all the global workflows and process..
          set_workspace_events if @evaluate_on.workspace_id_changed? # and change current event if workspace is changed.
          event_trigger_action(@evaluate_on.workspace) unless @evaluate_on.blocked? # and then process local events.
          trigger_approval_callback = true
        else
          Current.wf_process_id ||= SecureRandom.uuid
          Current.wf_jid = fetch_job_id_for_approval
          Thread.current[:approval_node_resumption] = true
          @evaluate_on.instance_variable_set(:@approval_node_resumption, true)
          Rails.logger.info "Resuming the workflow execution for module - #{@evaluate_on.inspect} and blocking event is #{@evaluate_on.wf_event_id} and #{@evaluate_on.workflow_event.inspect}"
          delete_event_context(EVENT_CONTEXT_FILE_NAME % {wf_jid: Current.wf_jid, workflow_id: @evaluate_on.workflow_event.workflow_id }) if Account.current.wf_seamless_exe?
          eval_on = @evaluate_on.workflow_event.check_events @user, @evaluate_on, @current_events
          @rules_matched = system_changes_present?(eval_on)
          trigger_approval_callback = false
        end
        auto_reply if is_ticket_create?(args) && @account.workflow_feature_enabled?
        @error_obj = nil
        if @rules_matched
          clear_approval_status_if_set(@evaluate_on)
          construct_approval_meta(@evaluate_on, trigger_approval_callback, 'PROCESS_EXECUTION')
          # Final save after all workflow execution happens here.
          if @evaluate_on.is_a?(Itil::ItTask)
            save_task(@evaluate_on)
          else
            invoke_bulk_approval_group_creation(@evaluate_on, Current.wf_jid) if @evaluate_on.save
          end
          print_execution_count(:process_execution)
        end
        if ia_enabled_for_entity?(@evaluate_on)
          # Timer triggers IRP immediately (like approval), only web/orch delay until callback
          if web_or_orch_blocking_event?(@evaluate_on)
            store_ia_pending_in_redis(args, @evaluate_on)
          else
            enqueue_ia_worker_if_needed(args, @evaluate_on, @user)
          end
        end
        errors = @error_obj&.errors || @evaluate_on.errors
        if errors.any?
          Rails.logger.error "Error at evaluate on save - #{errors.messages}"
          NewRelic::Agent.notice_error(Workflow::Exceptions::Common::CustomRollback.new("Error at evaluate on save - #{errors.messages}"))
        end
        Helpdesk::MlTicketFieldSuggester.enqueue(@evaluate_on) if is_ticket_create?(args)
      rescue => e
        NewRelic::Agent.notice_error(Workflow::Exceptions::Base::UnexpectedError.new("Error while executing workflow | act_em: - #{e.message} | act_ec: - #{e.class}"))
        Rails.logger.info("workflow execution exception account_id: #{@account.try(:id)} evaluate_on: #{@evaluate_on.try(:id)} message: #{e.message}")
        Rails.logger.info("workflow execution exception account_id: #{@account.try(:id)} evaluate_on: #{@evaluate_on.try(:id)} backtrace: #{e.backtrace}")
      ensure
        # sending the ticket creation mail even if any exception or exiting the workflow execution due to limit reached.
        Thread.current[:"va_action_#{@evaluate_on&.id}_#{@account&.id}"] = nil
        Thread.current[:workflow_trigger_events] = nil
        unset_wf_event_trigger_ids(nil)
        Thread.current[:workspace_evaluate_on] = nil
        Thread.current[:observer_type] = nil
        Thread.current[:approval_node_resumption] = nil
        Thread.current[:is_workflow_triggered_approval] = nil
        RequestStore.store[:wf_associated_journey_hash] = nil
      end
    end

    private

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
