# frozen_string_literal: true

module Workflow
  module Callback
    module Executor
      class Base
        include Va::Util
        include Workflow::FunctionalDataUtil
        include Workflow::QueueWorkflow

        def resume_execution
          begin
            Rails.logger.info("Workflow::Callback::Executor::#{node_type.capitalize} resuming for #{node_type} node, can_log_workflow_execution:: #{can_log_workflow_execution?}, persist_context_on_resume::#{persist_context_on_resume?}, cascade_enabled:: #{cascade_enabled?}, can_trigger_workflows:: #{can_trigger_workflows?} ")
            set_thread_context
            set_wf_event_trigger_ids(wf_trigger_event)
            nullify_waiting_event_id
            log_workflow_execution
            return unless can_trigger_workflows?
            store_context_on_resume
            trigger_execution
          rescue => e
            handle_exception(e)
            raise e
          ensure
            clear_thread_context
          end
        end

        private

        # :nocov:
        def node_type
          raise NotImplementedError
        end
        # :nocov:

        def set_thread_context
          Thread.current[va_action_key] = true
          Thread.current[:observer_doer_id] = user.try(:id)
          Thread.current[:workspace_evaluate_on] = evaluate_on
          Current.wf_process_id = args[:wf_process_id]
          Current.exec_wf_count = args[:exec_wf_count]
          Current.wf_jid = args[:wf_jid]
        end

        def clear_thread_context
          Thread.current[va_action_key] = nil
          Thread.current[:observer_doer_id] = nil
          Thread.current[:workspace_evaluate_on] = nil
          Current.wf_process_id = nil
          Current.exec_wf_count = nil
          Current.wf_jid = nil
        end

        # :nocov:
        def read_context_data(file_name)
          begin
            context_data = CloudAdapter::Storage.read(file_name, S3_CONFIG[:bucket])
            JSON.load(context_data)
          rescue Aws::S3::Errors::NoSuchKey => ex
            NewRelic::Agent.notice_error(ex)
            Rails.logger.info("[Workflow::Callback::Executor]::#{node_type.capitalize} Failed to read context data - Aws::S3::Errors::NoSuchKey, acc: #{Account.current.id} file_name:: #{file_name} error:: #{e.inspect}")
            {}
          rescue => e
            NewRelic::Agent.notice_error(e)
            Rails.logger.info("[Workflow::Callback::Executor]::#{node_type.capitalize} Failed to read context data, acc: #{Account.current.id} file_name:: #{file_name} error:: #{e.inspect}")
          end
        end
        # :nocov:

        def find_record(scope, id, entity_name, additional_conditions = {})
          record = scope.find_by(id: id, **additional_conditions)
          raise Workflow::Exceptions::Common::RecordNotFound.new("#{entity_name} Not Found for Resume Special Event", details: { "#{entity_name.downcase}_id".to_sym => id }) unless record
          record
        end

        def find_user(user_id)
          @user = Account.current.all_users.where(deleted: false, blocked: false).find_by(id: user_id)
        end

        def nullify_waiting_event_id
        end

        def wf_trigger_event
        end

        # :nocov:
        def store_context_on_resume
          return unless persist_context_on_resume?
          event.store_node_context(evaluate_on, node_type, node_obj.data[:label_id], node_obj.wf_node.to_s, data_param['output'])
          event.triggered_event = triggered_event
        end

        def log_workflow_execution
          return unless can_log_workflow_execution?
          if Account.current.er_wf_execution_job_id?
            job_id = execution_job_tracker(evaluate_on, workflow.id, { tracker_method: :log_workflow_execution }).load_job_id
          else
            job_id = load_job_id(evaluate_on, workflow.id)
          end
          build_and_push_workflow_log(job_id)
          Rails.logger.info("Execution of special node - workflow event id :: #{workflow.events.find_by(id: meta_data['next_event_id'])&.id} and account_id: #{Account.current.id}")
        end

        def build_and_push_workflow_log(job_id)
          workflow_log = Workflow::Log.new
          workflow_log.set_central_properties(
            meta_data, workflow.module_type, workflow.name, node_obj.label, meta_data['node_id'],
            response_data, job_id, evaluate_on.human_display_id, node_type.to_s, workflow.workspace_id
          )
          workflow_log.safe_send(:push_to_central_v2)
        end

        def can_log_workflow_execution?
          true
        end

        def persist_context_on_resume?
          true
        end
        # :nocov:

        def va_action_key
          "va_action_#{evaluate_on.id}_#{Account.current.id}".to_sym
        end

        def can_trigger_workflows?
          event.present? || (cascade_enabled? && is_global_workflow)
        end

        # :nocov:
        def cascade_enabled?
          Account.current.wf_seamless_exe?
        end

        def trigger_execution
          if cascade_enabled?
            execute_cascade_workflows
          else
            execute_standalone_workflow
          end
        end

        def execute_cascade_workflows
          @evaluate_on = resume_workflow_after_callback(event, @evaluate_on, user, event.workflow) if event.present?
          current_wf_data = load_event_context(workflow.id) unless @evaluate_on.try(:blocked?)
          current_wf_data = current_wf_data&.select { |key, _| PERMITTED_KEYS.include?(key) }
          @evaluate_on = execute_untriggred_workflows(current_wf_data, @evaluate_on, is_global_workflow) if current_wf_data.present? && @evaluate_on.present?
          Rails.logger.info("WORKFLOW::EXECUTIONWORKER:: hidden event after event processing - #{@evaluate_on&.wf_event_id} and account_id: #{Account.current.id}")
          save_evaluate_on(@evaluate_on) if @evaluate_on.present?
        end
        # :nocov:

        def execute_standalone_workflow
          Rails.logger.info "Resuming #{node_type} workflow execution for entity_id: #{evaluate_on.id} hidden_event_id: #{event.id} workflow_id: #{event.workflow_id}"
          Current.wf_process_id = SecureRandom.uuid
          delete_event_context_if_seamless_enabled
          @evaluate_on = resume_workflow_after_callback(event, @evaluate_on, user, event.workflow)
          trigger_callback = false
          Rails.logger.info("execute_standalone_workflow:: next_iteration:: #{@evaluate_on.instance_variable_get(:@next_iteration)}, skip_next_iteration:: #{Thread.current[:skip_next_iteration]}")
          trigger_callback = true if @evaluate_on.instance_variable_get(:@next_iteration) && !Thread.current[:skip_next_iteration]
          construct_approval_meta(@evaluate_on, trigger_callback, 'APPROVAL_RESUMPTION_EXECUTOR')
          save_evaluate_on(@evaluate_on) if system_changes_present?(@evaluate_on)
          print_execution_count(:special_event)
          return unless @evaluate_on.errors.any?
          log_error
        end

        def delete_event_context_if_seamless_enabled
          delete_event_context(EVENT_CONTEXT_FILE_NAME % { wf_jid: Current.wf_jid, workflow_id: event.workflow_id }) if Account.current.wf_seamless_exe?
        end

        def log_infos(message, *additional_tags)
          tags = []
          tags.concat(additional_tags)
          Rails.logger.tagged(*tags) do
            Rails.logger.info(message)
          end
        end

        def log_error
          Rails.logger.error "Error while saving entity for account_id: #{Account.current.id} entity_id: #{@evaluate_on.id} error_message: #{@evaluate_on.errors.messages}"
          NewRelic::Agent.notice_error("Workflow::Exceptions::#{node_type.capitalize}::StandaloneWfEntitySave".constantize.new(@evaluate_on.errors.messages, details: {acc: Account.current.id }))
        end

        def handle_exception(exception)
          Rails.logger.info("Exception while resuming workflow #{node_type} execution:: error_msg: #{exception.message}, account_id:: #{Account.current.id}")
          Rails.logger.info("Exception backtrace: #{exception.backtrace.join("\n")}")
          NewRelic::Agent.notice_error("Workflow::Exceptions::#{node_type.capitalize}::ResumptionCallbackFailure".constantize.new(exception.message, details: {acc: Account.current.id }))
        end
      end
    end
  end
end
