# frozen_string_literal: true
module Va
  module EventContext
    EVENT_CONTEXT_FILE_NAME = 'event_context/%{wf_jid}/%{workflow_id}.txt'

    def file_name(wf_id = nil)
      EVENT_CONTEXT_FILE_NAME % {wf_jid: Current.wf_jid, workflow_id: wf_id }
    end

    def store_event_context
      return if @current_wf_data.nil? || Current.wf_jid.nil?

      update_ws_id_changes
      workflow_id = @evaluate_on.web_orch_event&.workflow_id || approval_event
      return unless workflow_id

      workflow_id = resolve_workflow_id(workflow_id, @evaluate_on)
      Rails.logger.info "DATA_WRITTEN_TO_S3 #{@current_wf_data}"
      Rails.logger.info "FILE_WRITE_PARAMS WORKFLOW_ID: #{workflow_id}, WF_JID: #{Current.wf_jid}"
      file_write = CloudAdapter::Storage.store(file_name(workflow_id), @current_wf_data.to_json, S3_CONFIG[:bucket])
      set_evc_redis(workflow_id) if file_write
    end

    def update_ws_id_changes
      return if @evaluate_on.workspace_id_change.nil?

      @current_wf_data['ws_changed'] = @evaluate_on.workspace_id_change
    end

    def resolve_workflow_id(workflow_id, evaluate_on)
      workflow = Account.current.workflows.find_by(id: workflow_id)
      if Account.current.er_subflows? && workflow.subflow?
        workflow = Workflow::WorkflowNode.find_by(id: evaluate_on.instance_variable_get(:@subflow_node_id)).workflow
        workflow.loop_block? ? Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, subflow_id: workflow.id)&.node&.workflow_id : workflow.id
      elsif Account.current.er_wf_loop_node? && workflow.loop_block?
        Workflow::WorkflowNode.find_by(id: evaluate_on.instance_variable_get(:@loop_node_id)).workflow_id
      else
        return workflow_id
      end
    end

    def approval_event
      evaluate_on_obj = @evaluate_on.is_a?(Itil::ItTask) ? @evaluate_on.taskable : @evaluate_on
      return false unless [Helpdesk::Ticket, Itil::Change].include?(evaluate_on_obj.class)

      !evaluate_on_obj.workflow_approval_info.nil? && evaluate_on_obj.approval_meta_info[:workflow_id]
    end

    def set_evc_redis(workflow_id)
      redis_key = Itil::RedisKeys::WF_EVENT_CONTEXT % {wf_jid: Current.wf_jid, workflow_id: workflow_id }
      BaseRedis.set_key_and_expiry(redis_key, true, 20.minutes.to_i)
    end

    def load_event_context(wf_id) # memoize this
      return {} if wf_id.blank?
      begin
        f_name = file_name(wf_id)
        data = JSON.load(CloudAdapter::Storage.read(f_name, S3_CONFIG[:bucket]))
        delete_event_context(f_name)
        return data
      rescue Aws::S3::Errors::NoSuchKey => ex
        # :nocov:
        NewRelic::Agent.notice_error(ex)
        # :nocov:
        Rails.logger.info "Error while loading / deleting the file - key not found"
        {}
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.info "Error while loading / deleting the file #{e.message}"
        return {}
      end
    end

    def delete_event_context(f_name)
      CloudAdapter::Storage.delete(f_name, S3_CONFIG[:bucket])
    end
  end
end
