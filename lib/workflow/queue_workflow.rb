# frozen_string_literal: true
module Workflow
  module QueueWorkflow
    include Va::Util

    EVENT_ID_COLLECT_TRANSACTIONS = %w[create update].freeze

    # this calls untriggered matched workflows after webrequest/orch execution completes.
    def execute_untriggred_workflows(wf_meta, evaluate_on, is_global_workflow)
      intialize_params(evaluate_on, wf_meta)
      Rails.logger.info "Inside untriggered workflows for account id: #{Account.current.id} ticket_wf_trigger_event #{evaluate_on}_#{Current.wf_event_trigger_ids}"
      untriggered_wf_events = Workflow::WfBase.where(account_id: Account.current.id, id: wf_meta['matched_workflows']).active.order_by_position.collect(&:main_event)
      set_current_data(untriggered_wf_events)
      @current_wf_data['ws_changed'] = wf_meta['ws_changed']
      evaluate_on = check_event_list(untriggered_wf_events) if untriggered_wf_events.present?
      return evaluate_on if evaluate_on.blocked? || !(is_global_workflow && @current_wf_data['matched_workflows'].empty?)# is_global_workflow -> to process local workflow, the lastest triggered wf should be a global wf.

      # to trigger local workflows after global workflow execution
      Rails.logger.info "Executing Local workspace workflows for account: #{Account.current.id}_#{@evaluate_on.display_id}"
      set_workspace_events(wf_meta['ws_changed']) if is_global_workflow && (wf_meta['ws_changed'].present? || @evaluate_on.workspace_id_change)
      event_trigger_action(evaluate_on.workspace)
    end

    private

    # This sets workspace/account as instance and fetches matching events from ES/DB.
    def event_trigger_action(workspace)
      @latest_workspace = workspace
      wf_events_list = workflow_events_list
      set_current_data(wf_events_list) if Account.current.wf_seamless_exe? || @evaluate_on.non_blocking_approval_enabled?
      check_event_list(wf_events_list)
    end

    # This is used to set workspace changed as current events if workspace is assigned via workflows. *Note - Update events are not called for this action.
    def set_workspace_events(workspace_changes = nil)
      @current_events = { workspace_id: (@evaluate_on.workspace_id_change.nil? ? workspace_changes : [@evaluate_on.workspace_id_was, @evaluate_on.workspace_id]) }
    end

    # Passes through each matching event and executes the nodes until it multi-event/approval/no other workflow is found.
    def check_event_list(events)
      events.each do |workflow_event|
        Current.wf_process_id ||= SecureRandom.uuid
        break if Account.current.system_trigger_workflow_enabled? && workflow_event.check_execution_limit(@evaluate_on, false)
        next if @wf_trigger_event.present? && workflow_event.workflow_id.in?(@wf_trigger_event)
        if workflow_event.workflow.present? && !workflow_event.workflow.active?
          Rails.logger.info "Non-active wf_event id- #{workflow_event.id}- acc_id-#{Account.current.id}"
          next
        end
        Current.exec_wf_count ||= 0
        Current.exec_wf_count = Current.exec_wf_count.to_i + 1
        set_wf_event_trigger_ids(@wf_trigger_events << workflow_event.workflow_id) if EVENT_ID_COLLECT_TRANSACTIONS.include?(@current_transaction) && !system_triggered?
        @current_wf_data['matched_workflows'].delete(workflow_event.workflow_id) if Account.current.wf_seamless_exe? || @evaluate_on.non_blocking_approval_enabled?
        # this is sent in webreq/orch meta-param to identify the S3 file write.
        Current.wf_main_event = true if @current_wf_data.present? && Current.wf_jid.present?
        eval_on = execute_workflow_event(workflow_event)
        if system_changes_present?(eval_on)
          @rules_matched = true
          Rails.logger.info "Workflow Event Matched - #{workflow_event.id},  account_id - #{Account.current.id}, workflow id : #{workflow_event.workflow_id}, display_id: #{@evaluate_on.display_id}  "
        else
          Current.exec_wf_count = Current.exec_wf_count.to_i - 1
          Rails.logger.info "none of the actions executed for the workflow #{workflow_event.workflow_id}"
          unset_wf_event_trigger_ids(workflow_event.workflow_id)
        end
        break if @evaluate_on.blocked?
      end
      store_event_context if seamless_web_orch? || non_blocking_approval?
      Rails.logger.info "[TOTAL_PROCESSED_WORKFLOWS][CHECK_EVENT_LIST] #{Current.wf_event_trigger_ids}"
      @evaluate_on
    end

    def execute_workflow_event(workflow_event)
      if Account.current.er_subflows? && workflow_event.event_matched?(@user, @evaluate_on, @current_events)
        begin
          service = Workflow::WorkflowPassThroughService.new(
            flow_root: workflow_event,
            workflow: workflow_event.workflow,
            evaluate_on: @evaluate_on,
            doer: @user
          )
          service.execute
        rescue Workflow::Exceptions::Loop::InvalidCollectionError => e
          Rails.logger.info("Exception while processing workflow execution, msg: #{e.message}")
          return @evaluate_on
        end
      else
        workflow_event.check_events @user, @evaluate_on, @current_events
      end
    end

    # In ESM enabled case, we need to match custom field events based on workspace. Will be using this thread to fetch workspace and match.
    def set_current_entity
      Thread.current[:workspace_evaluate_on] = @evaluate_on
    end

    def seamless_web_orch?
      Account.current.wf_seamless_exe? && Current.wf_locked && @evaluate_on.web_orch_event.present?
    end

    def non_blocking_approval?
      evaluate_on_obj = @evaluate_on.is_a?(Itil::ItTask) ? @evaluate_on.taskable : @evaluate_on
      return false unless [Helpdesk::Ticket, Itil::Change].include?(evaluate_on_obj.class)

      !evaluate_on_obj.workflow_approval_info.nil? && (evaluate_on_obj.approval_meta_info[:next_node].nil? || evaluate_on_obj.non_blocking_approval_enabled?)
    end

    def auto_reply
      begin
        @evaluate_on.autoreply
      rescue SocketError, Net::OpenTimeout, Net::ReadTimeout => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error("Error while autoreply - #{e.message}")
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error("Uncaught Error while autoreply - #{e.message}")
      end
    end

    # When fetching of events from ES fails, we fetch it from DB. We fetch all workflows inspite of the current events.
    def workflow_events_list_from_db
      # to-do - fetch asset and task workflows using single query - Mohana
      all_items = @latest_workspace.safe_send('ws_all_workflows')
      workflows = all_items.public_send("#{module_name}_workflows").active.exclude_deleted.where(workflow_type: Workflow::TYPES[:event_based]).order_by_position.includes(:main_event)
      if module_name.eql?('configitem')
        path_ids = @evaluate_on.ci_type.path_ids.push(Admin::WorkflowsHelper::ALL_ASSETS_ID)
        workflows.collect { |wf| wf.main_event if path_ids.include?(wf.additional_config[:asset_type_id]) }.compact
      elsif module_name.eql?('ittask')
        # Check task parent
        task_parent_id = Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[@evaluate_on.taskable_type.demodulize.downcase.to_sym]
        workflows.select { |wf| task_parent_id == wf.additional_config[:task_parent_id] }.collect(&:main_event)
      else
        workflows.collect(&:main_event)
      end
    end

    def compose_values(input)
      any_value = '"--"'
      input.nil? ? [any_value, '""'] : [input.to_s.to_json, any_value]
    end

    # Fetch only workflows that has matching current events. We use workflow_events to fetch data.
    def workflow_events_list_from_esv2
      page = 1
      size_per_page = 100
      filter_wf = []
      @current_events.each do |k, v|
        if v.is_a?(Array)
          from_value = compose_values(v[0])
          to_value = compose_values(v[1])
          filter_wf.push({"event_name" => k, "from" => from_value, "to" => to_value})
        else
          filter_wf.push({"event_name" => k, "value" => compose_values(v)})
        end
      end
      no_of_records = size_per_page
      results = []
      while no_of_records > 0
        search_results = search_events(filter_wf, page, size_per_page)
        results.push(search_results)
        no_of_records = search_results.total - (page * size_per_page)
        page = page + 1
      end
      results.flatten
    end

    def search_events(filter_wf, page, size_per_page)
      offset = size_per_page * (page.to_i - 1)
      qh = Search::V2::QueryHandler.new({
        account_id: Account.current.id,
        context: :filter_workflow_events,
        es_models: { 'workflow' => { model: 'Workflow::WorkflowEvent', associations: ['workflow'] } },
        types: ['workflow'],
        current_page: page,
        offset: offset,
        fallback: true,
        es_params:    Hash.new.tap do |es_params|
          es_params[:account_id] = Account.current.id
          es_params[:filter_wf] = filter_wf
          es_params[:workflow_module] = module_name
          es_params[:workflow_status] = Workflow::STATES[:active]
          es_params[:size] = size_per_page
          es_params[:offset] = offset
          es_params[:from] = offset
          es_params[:asset_type_ids] = @evaluate_on.ci_type.path_ids.push(Admin::WorkflowsHelper::ALL_ASSETS_ID) if es_params[:workflow_module] == "configitem"
          es_params[:freshquery] = build_freshquery(es_params[:workflow_module])
        end
        })

      ur = ::Utils::Retry
      rc_proc = -> (context) do
        e = context[:exception]
        (e && e.message.include?('SearchService::Errors::IndexRejectedException')) || (return false)
        info = {class: e.class, message: e.message, count: context[:try], wait: context[:wait]}
        ::Utils::TaggedLogger.info(info, 'RetryOnException')
        true
      end
      ctx = ur.try_with_backoff!(
        calc_next_wait: ur::BACKOFF_DECORRELATED_JITTER.call(),
        retry_condition: rc_proc
      ) do |_c|
        qh.query_results
      end
      ctx[:result]
    end

    # Any new field mapped to ES in workflow and needs to filtered should be built here.
    def build_freshquery(es_module)
      query = []
      query.push("task_parent_id:#{Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[@evaluate_on.taskable_type.demodulize.downcase.to_sym]}") if es_module.eql?('ittask')
      query.push("workspace_id:#{@latest_workspace.display_id}")
      query.push("(deleted: false OR deleted: null)")
      query.join(' AND ')
    end

    # Just a rescue block to fetch events.
    def workflow_events_list
      begin
        workflow_events = workflow_events_list_from_esv2
        # After the following change https://github.com/freshdesk/itildesk/pull/23169, on update of WorkflowEvent, model changes are published to Central.
        # Search service consume the events and index it on their end. During Workflow execution, Search service will be queried to fetch the Workflows matching the
        # current event. The results will include non-main events too. Filter out the non-main events and return the result.
        workflow_events = workflow_events.select(&:main_event?)
      rescue => e
        NewRelic::Agent.notice_error(e)
        workflow_events = workflow_events_list_from_db
      end
      FsLogger.workflow({a:"#{Account.current.id}", ec: workflow_events.count, ty:1}.to_json)
      workflow_events
    end

    def is_ticket_create?(args)
      args[:current_transaction].eql?("create") && @evaluate_on.is_a?(Helpdesk::Ticket)
    end

    def module_name
      @module_name ||= @evaluate_on.class.module_name
    end

    def system_triggered?
      @system_trigger && @user&.system_user?
    end

    def intialize_params(evaluate_on, current_wf_data)
      @evaluate_on = evaluate_on
      @wf_trigger_event = Current.wf_event_trigger_ids
      @wf_trigger_events = @wf_trigger_event.dup
      @user = User.find_by(id: current_wf_data['user'], account_id: Account.current.id) if current_wf_data['user']
      @current_events = current_wf_data['current_events'].symbolize_keys
      @current_transaction = current_wf_data['current_transaction']
      @system_trigger = current_wf_data['system_trigger']
    end

    def set_current_data(event_list)
      @current_wf_data = { 'user' => @user&.id, 'current_transaction' => @current_transaction, 'current_events' => @current_events.symbolize_keys, 'system_trigger' => @system_trigger, 'matched_workflows' => event_list.collect(&:workflow_id) }
    end

    def fetch_job_id_for_approval
      # Fetches the job id for approval, handling subflow, loop, and loop-subflow approval cases.
      # Sets relevant instance variables on @evaluate_on for downstream logic.
      result = BaseRedis.get_value_from_hash_key(Itil::RedisKeys::WF_APPROVAL_JOB_IDS % { account_id: Account.current.id }, "#{@evaluate_on.display_id}_#{@evaluate_on.wf_event_id}") || Current.wf_jid

      return result unless result.include?(Workflow::Constants::APPROVAL_JOB_ID_DELIMITER) || result.include?(Workflow::Constants::LOOP_APPROVAL_JOB_ID_DELIMITER)

      if loop_subflow_approval?(result)
        parts = result.split(Workflow::Constants::LOOP_APPROVAL_JOB_ID_DELIMITER)
        # parts[0] = "<wf_jid>*<subflow_node_id>"
        # parts[1] = "<loop_node_id>*<current_itr>*<total_itr>"
        subflow_parts = parts[0].split(Workflow::Constants::APPROVAL_JOB_ID_DELIMITER)
        subflow_node_id = subflow_parts.last.to_i
        loop_parts = parts[1].split(Workflow::Constants::APPROVAL_JOB_ID_DELIMITER)
        loop_node_id = loop_parts[0].to_i
        current_iteration = loop_parts[1].to_i
        total_iteration = loop_parts[2].to_i
        @evaluate_on.instance_variable_set(:@subflow_node_id, subflow_node_id)
        @evaluate_on.instance_variable_set(:@loop_node_id, loop_node_id)
        @evaluate_on.instance_variable_set(:@current_iteration, current_iteration)
        @evaluate_on.instance_variable_set(:@total_iteration, total_iteration)
        return subflow_parts[0]
      elsif subflow_approval?(result)
        parts = result.split(Workflow::Constants::APPROVAL_JOB_ID_DELIMITER)
        return parts.first unless parts.last.match?(/^\-?\d+$/)
        subflow_node_id = parts.last.to_i
        @evaluate_on.instance_variable_set(:@subflow_node_id, subflow_node_id)
        return parts[0]
      elsif loop_approval?(result)
        parts = result.split(Workflow::Constants::APPROVAL_JOB_ID_DELIMITER)
        return parts.first unless parts[1].match?(/^\-?\d+$/) && parts.last.match?(/^\-?\d+$/)
        loop_node_id = parts[1].to_i
        current_iteration = parts[2].to_i
        total_iteration = parts[3].to_i
        @evaluate_on.instance_variable_set(:@loop_node_id, loop_node_id)
        @evaluate_on.instance_variable_set(:@current_iteration, current_iteration)
        @evaluate_on.instance_variable_set(:@total_iteration, total_iteration)
        return parts[0]
      else
        return result
      end
    end

    def loop_subflow_approval?(result)
      Account.current.er_subflows? && result.include?(Workflow::Constants::LOOP_APPROVAL_JOB_ID_DELIMITER) && result.split(Workflow::Constants::LOOP_APPROVAL_JOB_ID_DELIMITER).length == 2
    end

    def subflow_approval?(result)
      Account.current.er_subflows? && result.include?(Workflow::Constants::APPROVAL_JOB_ID_DELIMITER) && result.split(Workflow::Constants::APPROVAL_JOB_ID_DELIMITER).length == 2
    end

    def loop_approval?(result)
      Account.current.er_wf_loop_node? && result.include?(Workflow::Constants::APPROVAL_JOB_ID_DELIMITER) && result.split(Workflow::Constants::APPROVAL_JOB_ID_DELIMITER).length == 4
    end
  end
end
