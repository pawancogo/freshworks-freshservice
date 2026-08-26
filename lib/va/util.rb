# frozen_string_literal: true
module Va::Util
	include Va::EventContext
  include Workflow::CommonMethods::LoopHelpers

  ATTR_MAP = {"Helpdesk::Ticket" => "ticket", "Itil::Problem" => "problem", "Itil::Change" => "change",
              "Itil::Release" => "release", "User" => "user", "Helpdesk::Note" => "note",
              "Cmdb::ConfigItem" => "asset", 'Itil::ItTask' => 'ittask'}.freeze

	def zendesk_import?
		Thread.current["zenimport_#{account_id}"]
	end

	def freshdesk_webhook?
		Thread.current[:http_user_agent] == 'Freshdesk'
	end

	def through_automator? id
		Thread.current[:"va_action_#{id}_#{Account.current.id}"]
	end

	def set_wf_event_trigger_ids(value)
		events = Current.wf_event_trigger_ids || []
		if value.present?
		  events = events | Array.wrap(value)
			events.uniq!
		end
		Current.wf_event_trigger_ids = events
	end

  def unset_wf_event_trigger_ids(value)
    events = Current.wf_event_trigger_ids || []
    if value.present? && value.in?(events)
    	@wf_trigger_events.delete(value) if Account.current.wf_trigger_event_clear? && @wf_trigger_events.present?
      Current.wf_event_trigger_ids.delete(value)
    else
    	@wf_trigger_events = nil if Account.current.wf_trigger_event_clear? && @wf_trigger_events.present?
      Current.wf_event_trigger_ids = nil
    end
  end

  def map_class class_name
    ATTR_MAP[class_name]
  end

	def nullify_wf_event_id(evaluate_on)
	  evaluate_on.wf_event_id = nil
	  evaluate_on.save
	end

	def print_execution_count(type)
		return if Current.wf_locked
		execution_count = $redis_others.get(Itil::RedisKeys::WF_EXECUTION_COUNT % {wf_process_id: Current.wf_process_id})&.to_i || 0
		FsLogger.workflow({a: Account.current.id, exc: execution_count, ty: Va::Constants::LOG_TYPE[type], pid: Current.wf_process_id, wfc: Current.exec_wf_count }.to_json)
	end

  def system_changes_present?(evaluate_on)
    evaluate_on.present? && evaluate_on.instance_variable_get('@wf_action_executed') == true
	end

  def get_meta_details(evaluate_on)
    {
      account_id: Account.current.id,
      pod: PodConfig['CURRENT_POD'],
      region: PodConfig['CURRENT_REGION'],
      entity_id: evaluate_on.id,
      entity_type: evaluate_on.class.name,
      wf_process_id: Current.wf_process_id,
      exec_wf_count: Current.exec_wf_count,
      wf_jid: Current.wf_jid,
      wf_event_trigger_ids: Current.wf_event_trigger_ids,
      observer_doer_id: Thread.current[:observer_doer_id],
      observer_type: Thread.current[:observer_type]
    }
  end

  def construct_approval_meta(evaluate_on, trigger_callback, called_from)
    evaluate_on_obj = evaluate_on.is_a?(Itil::ItTask) ? evaluate_on.taskable : evaluate_on
    return unless [Helpdesk::Ticket, Itil::Change].include?(evaluate_on_obj.class) && approval_info_constructed?(evaluate_on_obj)

    trigger_callback ||= true if evaluate_on_obj.approval_meta_info[:linear_resumption]
    request_id = UUIDTools::UUID.timestamp_create.hexdigest
    Rails.logger.info "[CONSTRUCT_APPROVAL_META] - SOURCE #{called_from}, REQUEST_ID #{request_id}, CALLBACK #{trigger_callback}"
    if trigger_callback
      meta_infos = get_meta_details(evaluate_on_obj)
      wf_id = evaluate_on_obj.approval_meta_info[:workflow_id]
      workflow = Workflow::WfBase.find_by(account_id: Account.current.id, id: wf_id)
      meta_infos[:subflow_node_id] = evaluate_on.instance_variable_get(:@subflow_node_id) if Account.current.er_subflows? && workflow.subflow?
      if Account.current.er_wf_loop_node?
        meta_infos[:loop_node_id] = evaluate_on.instance_variable_get(:@loop_node_id)
        meta_infos[:current_iteration] = evaluate_on.instance_variable_get(:@current_iteration)
        meta_infos[:total_iteration] = evaluate_on.instance_variable_get(:@total_iteration)
        meta_infos[:next_iteration] = evaluate_on.instance_variable_get(:@next_iteration)
        meta_infos[:skip_next_iteration] = Thread.current[:skip_next_iteration] && !evaluate_on_obj.approval_meta_info[:linear_resumption]
        meta_infos[:loop_linear_resumption] = meta_infos[:current_iteration] < (meta_infos[:total_iteration] - 1) if evaluate_on_obj.approval_meta_info[:linear_resumption] && evaluate_on.instance_variable_get(:@subflow_node_id).present? && meta_infos[:loop_node_id].present?
      end
      evaluate_on_obj.approval_meta_info.merge!(meta_infos)
      evaluate_on_obj.approval_meta_info[:can_trigger_callback] = true
      evaluate_on_obj.approval_meta_info[:request_id] = request_id
    else
      evaluate_on_obj.approval_meta_info[:can_trigger_callback] = false
    end
    return unless evaluate_on.is_a?(Itil::ItTask)

    evaluate_on_obj.approval_meta_info[:entity_id] = evaluate_on.id
    evaluate_on_obj.approval_meta_info[:entity_type] = evaluate_on.class.name
  end

  def approval_info_constructed?(evaluate_on_obj)
    !evaluate_on_obj.workflow_approval_info.nil? && (evaluate_on_obj.approval_meta_info[:next_node].nil? || evaluate_on_obj.non_blocking_approval_enabled?)
  end

  def resume_workflow_after_callback(flow_root, evaluate_on, performer, workflow)
    Rails.logger.info('flow_root not present') && return if flow_root.blank?

    if Account.current.er_subflows?
      Rails.logger.info "POST_CALLBACK_TRIGGER #{self.class.name}"
      if workflow.subflow?
        # TODO: flow_root not present, then need to resolve output and resume parent workflow.
        resume_subflow(flow_root, evaluate_on, performer, workflow)
      elsif Account.current.er_wf_loop_node? && workflow.loop_block?
        get_orchestrator_service(flow_root, evaluate_on, performer, workflow)
      else
        service = Workflow::WorkflowPassThroughService.new(
          flow_root: flow_root,
          workflow: flow_root.workflow,
          evaluate_on: evaluate_on,
          doer: performer
        )
        service.execute
      end
    else
      flow_root&.safe_send(:pass_through, evaluate_on, performer)
    end
  rescue => e
    NewRelic::Agent.notice_error(e, { backtrace: e.backtrace })
    raise e
  end

  def get_orchestrator_service(flow_root, evaluate_on, performer, workflow, current_node = nil, context_manager = nil)
    args = { tracker_method: :post_callback_trigger }
    execution_job_id = get_execution_job_id(evaluate_on, workflow.id, args)

    begin
      if context_manager.nil?
        klass = Workflow::Factories::ContextManagerFactory.get_manager(flow_root.workflow.workflow_type)
        context_manager = klass.new(flow_root: flow_root, workflow: flow_root.workflow, evaluate_on: evaluate_on, execution_job_id: execution_job_id)
      end
      next_node_meta = current_node ? { next_node: flow_root.flow[current_node] } : {}
      Rails.logger.info "Callback from flint #{flow_root.id} for evaluate_on ##{evaluate_on.id}, execution_job_id: #{execution_job_id}, current_node: #{current_node}, next_node_meta: #{next_node_meta}, context_manager present: #{context_manager.present?}"
      service = Workflow::LoopPassThroughService.new(
        flow_root: flow_root,
        workflow: flow_root.workflow,
        evaluate_on: evaluate_on,
        doer: performer,
        execution_job_id: execution_job_id,
        context_manager: context_manager,
        next_node_meta: next_node_meta
      )
      result = service.execute

      result = schedule_kairos_next_iteration(result, flow_root, evaluate_on, performer, execution_job_id, workflow, context_manager, service)

      Rails.logger.info("After the continuation of the hidden event callback [result]:: #{result.inspect}")
      evaluate_on = result[:evaluate_on]
      evaluate_on.instance_variable_set(:@loop_block_meta, nil) # Clear loop context for next iteration
      if result[:should_break]
        Rails.logger.info("[result[:should_break]:: #{result[:should_break]}")
        build_loop_activites_and_return(evaluate_on, execution_job_id, service.context_manager)
      elsif result[:next_iteration]
        Rails.logger.info('[Orchestrator] Next iteration required')
        current_iteration = evaluate_on.instance_variable_get(:@current_iteration) || 0
        loop_node_id = evaluate_on.instance_variable_get(:@loop_node_id)
        workflow_node = Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, wf_node_id: loop_node_id).node
        evaluate_on.instance_variable_set(:@current_iteration, current_iteration + 1)
        manager = Workflow::LoopOrchestrator.new(
          flow_root: workflow_node.event,
          workflow: workflow_node.workflow,
          evaluate_on: evaluate_on,
          doer: performer,
          execution_job_id: execution_job_id,
          base_context_manager: service.context_manager,
          current_node: workflow_node.wf_node
        )
        Rails.logger.info("[Orchestrator] Resuming loop with current_iteration:: #{evaluate_on.instance_variable_get(:@current_iteration)}")
        result = manager.execute
        evaluate_on = result[:evaluate_on]
        result[:should_break] ? build_loop_activites_and_return(evaluate_on, execution_job_id, manager.base_context_manager) : resume_loop_parent_workflow(evaluate_on, performer)
        Rails.logger.info("[Orchestrator] returning evaluate_on:: #{evaluate_on.inspect}, result: #{result[:evaluate_on]}")
        return result[:evaluate_on]
      else
        Rails.logger.info('[Orchestrator] No next iteration, resuming loop parent workflow')
        resume_loop_parent_workflow(evaluate_on, performer, true)
        return evaluate_on
      end
    rescue Workflow::Exceptions::Subflow::SubflowDataMismatch => _e
      Rails.logger.info('Data mismatch exception while resuming get_orchestrator_service')
      build_loop_activites_and_return(evaluate_on, execution_job_id, context_manager, true)
    rescue => e
      Rails.logger.info("Exception raised in get_orchestrator_service, #{e.inspect}, #{e.backtrace}")
    end
  end

  private

  def schedule_kairos_next_iteration(result, flow_root, evaluate_on, performer, execution_job_id, workflow, context_manager, service)
    subflow_def, node_obj = fetch_subflow_def(evaluate_on)
    return result if Workflow::SubflowDef::TYPES[:do_while_loop] != subflow_def.wf_node || subflow_def.blank?
    Rails.logger.info("[Orchestrator] Scheduling the iteration to Kairos after the callback")
    strategy_class = Workflow::Factories::IterationStrategyFactory.get_executor(:do_while)
    strategy = strategy_class.new(
      flow_root: flow_root,
      workflow: flow_root.workflow,
      evaluate_on: evaluate_on,
      doer: performer,
      execution_job_id: execution_job_id,
      subflow_def: subflow_def,
      node: node_obj,
      context_manager: context_manager
    )
    idx = evaluate_on.instance_variable_get(:@current_iteration).to_i
    # scheduling next iteration or resuming parent workflow
    if !strategy.safe_send(:should_continue?, idx)
      result[:next_iteration] = false
      set_parent_context_from_loop(service, context_manager, evaluate_on, result, execution_job_id)
      return result
    end

    result = catch(:break_iteration) do
       strategy.safe_send(:schedule_next_iteration, result, evaluate_on)
       Rails.logger.info("[Orchestrator] DoWhile Iteration Scheduled to Kairos | counter = #{idx} | result = #{result.inspect} | workflow_id = #{workflow.id}")
    end
    result
  end

  def resume_subflow(flow_root, evaluate_on, performer, workflow)
    # TODO: flow_root not present to be handled.
    args = { tracker_method: :post_callback_trigger }
    execution_job_id = get_execution_job_id(evaluate_on, workflow.id, args)

    begin
      manager = Workflow::SubflowPassThroughManager.new(
        flow_root: flow_root,
        workflow: flow_root.workflow,
        evaluate_on: evaluate_on,
        doer: performer,
        execution_job_id: execution_job_id
      )
      should_break, evaluate_on = manager.execute
    rescue Workflow::Exceptions::Subflow::SubflowDataMismatch => e
      NewRelic::Agent.notice_error(e, custom_params: e.message[:args])
      build_activites_and_return(e.message[:evaluate_on], execution_job_id, true)
      BaseRedis.remove_key(get_trigger_event_data_key(execution_job_id, e.message[:evaluate_on]))
      return e.message[:evaluate_on]
    end
    should_break ? build_activites_and_return(evaluate_on, execution_job_id, false, manager.sf_context_manager) : resume_parent_workflow(evaluate_on, performer)
  end

  def get_execution_job_id(evaluate_on, workflow_id, args)
    Workflow::ExecutionJobTracker.new(evaluate_on, workflow_id, args).load_job_id
  end

  def build_activites_and_return(evaluate_on, execution_job_id, cleanup_parent = false, sf_context_manager = nil)
    # Create an empty parent workflow activity template and embed subflow content within it.
    flow_root, current_node = get_trigger_details(execution_job_id, evaluate_on)
    if flow_root.workflow.loop_block?
      context_manager = Workflow::ContextManagers::LoopContextManager.new(flow_root: flow_root, workflow: flow_root.workflow, evaluate_on: evaluate_on, execution_job_id: execution_job_id)
      if sf_context_manager.present?
        next_event = sf_context_manager.instance_variable_get(:@next_event)
        context_manager.instance_variable_set(:@subflow_next_event, next_event) if next_event.present?
      end
      update_subflow_execution_id(current_node, context_manager, evaluate_on)
      context_manager.send(:collect_action_changes)

      node = Workflow::WorkflowNodeMapping.find_by(subflow_id: flow_root.workflow.id).node
      flow_root = node.event
      wf_context_manager = Workflow::ContextManagers::Base.new(flow_root: flow_root, workflow: flow_root.workflow, evaluate_on: evaluate_on)
      if cleanup_parent # cleanup parent workflow's redis / s3 files
        context_manager.send(:handle_default_context)
        wf_context_manager.send(:handle_default_context)
      end
      return evaluate_on unless evaluate_on.instance_variable_get(:@has_subflow_changes)

      update_loop_execution_id(node.wf_node, wf_context_manager, evaluate_on)
      wf_context_manager.instance_variable_set(:@pop_workflow_ends, true) unless cleanup_parent
      wf_context_manager.send(:collect_action_changes)

      evaluate_on.instance_variable_set(:@subflow_system_changes, nil)
      evaluate_on.instance_variable_set(:@has_subflow_changes, nil)
      evaluate_on.instance_variable_set(:@loop_system_changes, nil)
      evaluate_on.instance_variable_set(:@has_loop_changes, nil)
    else
      context_manager = Workflow::ContextManagers::Base.new(flow_root: flow_root, workflow: flow_root.workflow, evaluate_on: evaluate_on)
      context_manager.send(:handle_default_context) if cleanup_parent # cleanup parent workflow's redis / s3 files

      return evaluate_on unless evaluate_on.instance_variable_get(:@has_subflow_changes)
      update_subflow_execution_id(current_node, context_manager, evaluate_on)
      context_manager.instance_variable_set(:@pop_workflow_ends, true) unless cleanup_parent
      context_manager.send(:collect_action_changes)

      evaluate_on.instance_variable_set(:@subflow_system_changes, nil)
      evaluate_on.instance_variable_set(:@has_subflow_changes, nil)
    end
    evaluate_on
  end

  def build_loop_activites_and_return(evaluate_on, execution_job_id, context_manager, cleanup_parent = false)
    # Create an empty parent workflow activity template and embed loopblock content within it.
    return evaluate_on unless evaluate_on.instance_variable_get(:@has_loop_changes)

    flow_root, current_node = get_loop_trigger_details(execution_job_id, evaluate_on)
    parent_context_manager = Workflow::ContextManagers::Base.new(flow_root: flow_root, workflow: flow_root.workflow, evaluate_on: evaluate_on)
    update_loop_execution_id(current_node, parent_context_manager, evaluate_on)
    parent_context_manager.instance_variable_set(:@pop_workflow_ends, true) unless cleanup_parent
    parent_context_manager.send(:collect_action_changes)
    parent_context_manager.send(:handle_default_context) if cleanup_parent

    evaluate_on.instance_variable_set(:@loop_system_changes, nil)
    evaluate_on.instance_variable_set(:@has_loop_changes, nil)
    evaluate_on
  end

  def get_trigger_details(execution_job_id, evaluate_on)
    trigger_event_data_key = get_trigger_event_data_key(execution_job_id, evaluate_on)
    Rails.logger.info "[CALLBACK_KEY] #{trigger_event_data_key}"
    trigger_event_data = JSON.parse(BaseRedis.get_key(trigger_event_data_key))
    flow_root_id = trigger_event_data['event_id']
    klass = trigger_event_data['flow_root_class'].constantize
    [klass.find_by(id: flow_root_id, account_id: Account.current.id), trigger_event_data['current_node']]
  end

  def get_loop_trigger_details(execution_job_id, evaluate_on)
    trigger_event_data_key = Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
      execution_job_id: execution_job_id,
      evaluate_on_id:   evaluate_on.id,
      loop_node_id:  evaluate_on.instance_variable_get(:@loop_node_id),
      current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
    }
    Rails.logger.info "[CALLBACK_KEY] #{trigger_event_data_key}"
    trigger_event_data = JSON.parse(BaseRedis.get_key(trigger_event_data_key))
    flow_root_id = trigger_event_data['event_id']
    klass = trigger_event_data['flow_root_class'].constantize
    [klass.find_by(id: flow_root_id, account_id: Account.current.id), trigger_event_data['current_node']]
  end

  def get_trigger_event_data_key(execution_job_id, evaluate_on)
    Itil::RedisKeys::TRIGGER_EVENT_DATA % {
      execution_job_id: execution_job_id,
      evaluate_on_id:   evaluate_on.id,
      subflow_node_id:  evaluate_on.instance_variable_get(:@subflow_node_id),
      current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
    }
  end

  def resume_parent_workflow(evaluate_on, performer)
    raise Workflow::Exceptions::Subflow::ParentTriggerEventContextNotPresent.new("ParentTriggerEventContextNotPresent") if evaluate_on.instance_variable_get(:@parent_trigger_event_context).nil?

    parent_trigger_event_context = evaluate_on.instance_variable_get(:@parent_trigger_event_context)
    Rails.logger.info("ParentTriggerEventContextPresent:: #{parent_trigger_event_context.inspect}")
    klass = parent_trigger_event_context['flow_root_class'].constantize
    flow_root_id = parent_trigger_event_context['event_id']
    flow_root = klass.find_by(id: flow_root_id, account_id: Account.current.id)
    if flow_root.workflow.loop_block?
      node = Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, subflow_id: flow_root.workflow.id).node
      evaluate_on.instance_variable_set(:@loop_node_id, node.id)
      evaluate_on.instance_variable_set(:@current_iteration, parent_trigger_event_context['current_iteration'])
      evaluate_on.instance_variable_set(:@total_iteration, parent_trigger_event_context['total_iteration'])
      current_node = parent_trigger_event_context['current_node']
      evaluate_on.remove_instance_variable(:@parent_trigger_event_context)

      execution_job_id = get_execution_job_id(evaluate_on, flow_root.workflow.id, { tracker_method: :post_callback_trigger })
      klass = Workflow::Factories::ContextManagerFactory.get_manager(flow_root.workflow.workflow_type)
      context_manager = klass.new(flow_root: flow_root, workflow: flow_root.workflow, evaluate_on: evaluate_on, execution_job_id: execution_job_id)

      update_subflow_execution_id(parent_trigger_event_context['current_node'], context_manager, evaluate_on) if evaluate_on.instance_variable_get(:@has_subflow_changes)
      Thread.current[:approval_node_resumption] = nil
      evaluate_on = get_orchestrator_service(flow_root, evaluate_on, performer, flow_root.workflow, current_node, context_manager)
      Rails.logger.info("resume_parent_workflow:: #{evaluate_on.inspect}")
      return evaluate_on
    else
      clear_context_variables(evaluate_on)
      service = Workflow::WorkflowPassThroughService.new(
        flow_root: flow_root,
        workflow: flow_root.workflow,
        evaluate_on: evaluate_on,
        doer: performer
      )
      update_subflow_execution_id(parent_trigger_event_context['current_node'], service.context_manager, evaluate_on) if evaluate_on.instance_variable_get(:@has_subflow_changes)
      service.execute
    end
  ensure
    evaluate_on.instance_variable_set(:@parent_trigger_event_context, nil)
  end

  def resume_loop_parent_workflow(evaluate_on, performer, update_iteration_ends = false)
    clear_context_variables(evaluate_on)
    raise Workflow::Exceptions::Subflow::ParentTriggerEventContextNotPresent.new("ParentTriggerEventContextNotPresent") if evaluate_on.instance_variable_get(:@parent_trigger_event_context).nil?

    parent_trigger_event_context = evaluate_on.instance_variable_get(:@parent_trigger_event_context)
    klass = parent_trigger_event_context['flow_root_class'].constantize
    flow_root_id = parent_trigger_event_context['event_id']
    flow_root = klass.find_by(id: flow_root_id, account_id: Account.current.id)
    service = Workflow::WorkflowPassThroughService.new(
      flow_root: flow_root,
      workflow: flow_root.workflow,
      evaluate_on: evaluate_on,
      doer: performer
    )

    update_loop_execution_id(parent_trigger_event_context['current_node'], service.context_manager, evaluate_on, update_iteration_ends) if evaluate_on.instance_variable_get(:@has_loop_changes)
    service.execute
  ensure
    evaluate_on.instance_variable_set(:@parent_trigger_event_context, nil)
  end

  def clear_context_variables(evaluate_on)
    evaluate_on.instance_variable_set(:@current_iteration, nil)
    evaluate_on.instance_variable_set(:@total_iteration, nil)
    evaluate_on.instance_variable_set(:@next_iteration, nil)
    Thread.current[:skip_next_iteration] = nil
    Thread.current[:approval_node_resumption] = nil
  end

  def update_subflow_execution_id(current_node, context_manager, evaluate_on)
    return unless evaluate_on.instance_variable_get(:@has_subflow_changes)

    # this is set for subflows activites. Refer collect_action_changes method in workers/workflow/subflow_context_manager.rb
    subflow_execution_id = "#{current_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"
    subflow_activity = evaluate_on.instance_variable_get(:@subflow_system_changes)
    subflow_activity[subflow_execution_id] = subflow_activity.delete(nil) if subflow_activity.key?(nil)
    evaluate_on.instance_variable_set(:@subflow_system_changes, subflow_activity)
    evaluate_on.instance_variable_set(:@current_subflow_execution_id, subflow_execution_id)

    context_manager.add_action_performed({
      name: :subflow_executed,
      subflow_execution_id: subflow_execution_id,
      subflow_node: current_node
    })
  end

  def update_loop_execution_id(current_node, context_manager, evaluate_on, update_iteration_ends = false)
    return unless evaluate_on.instance_variable_get(:@has_loop_changes)

    loop_execution_id = "#{current_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"
    loop_activity = evaluate_on.instance_variable_get(:@loop_system_changes)
    if loop_activity.key?(nil)
      current_iteration = loop_activity[nil][:rule][:properties][:loop_info][:current_iteration]
      loop_execution_id = "#{loop_execution_id}_#{current_iteration}"
      loop_activity[loop_execution_id] = loop_activity.delete(nil)
      loop_activity[loop_execution_id][:rule][:properties][:loop_info][:execution_id] = loop_execution_id
      loop_activity[loop_execution_id][:rule][:properties][:loop_info][:iteration_end] = true if update_iteration_ends

      data = loop_activity.delete(loop_execution_id)
      loop_activity = { loop_execution_id => data }.merge(loop_activity) # preserve the first record in first position
    end
    evaluate_on.instance_variable_set(:@loop_system_changes, loop_activity)
    evaluate_on.instance_variable_set(:@current_loop_execution_id, loop_execution_id)

    Rails.logger.info "loop_activity #{loop_activity}"
    loop_activity.each do |_loop_execution_id, data|
      next unless data.is_a?(Hash) && data.dig(:rule, :properties, :loop_info)

      loop_info = data.dig(:rule, :properties, :loop_info)
      context_manager.add_action_performed({
        name: "loop_executed_#{loop_info[:current_iteration]}",
        loop_execution_id: loop_info[:execution_id],
        loop_node: current_node,
        counter: loop_info[:current_iteration]
      })
    end
  end

	# Consider 2 workflows which is configured against SR is raised event. First workflow sends out an approval.
	# Second workflow has a condition node to validate approval status like `When a service approval is Requested`.
	# During workflow execution we are setting the parent entity (Ticket/Change) approval status as Requested because first workflow has sent out an approval
	# (see the change in set_approval_status method in lib/va/action.rb). Once workflows are ran, parent entity is saved, prior to save clearing the approval status here because
	# when an approval is saved, the parent entity approval status is updated via after_save callback in approval model. If clearing is not done here, then during save of change,
	# approval status is updated. This is fine if approvals are not handled via Approval service. Once approvals are handled via Approval service, then itil_desk consumes kafka message
	# from Approval service and updates change's status while in parallel, change approval status is updated via workflows too when change is saved.
	# This may cause concurrency issues and hence clearing status here.
	def clear_approval_status_if_set(evaluate_on)
		evaluate_on.approval_status = evaluate_on.approval_status_was if evaluate_on.is_a?(Itil::Change) && evaluate_on.approval_status_changed? &&
			evaluate_on.changes[:approval_status][1] == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
		evaluate_on.itil_ticket.approval_status = evaluate_on.itil_ticket.approval_status_was if evaluate_on.is_a?(Helpdesk::Ticket) && evaluate_on.itil_ticket.approval_status_changed?
	end

	def invoke_bulk_approval_group_creation(evaluate_on, wf_jid)
		return if !Itil::Approval::ITIL_APPROVABLES.include?(evaluate_on.class.name) || evaluate_on.workflow_approval_info.blank?

		::ApprovalGroup::Handlers::BulkCreationHandler.call(
      act_on: evaluate_on, workflow_approval_info: evaluate_on.workflow_approval_info, callback_details: evaluate_on.approval_meta_info, wf_jid: wf_jid
    )
		wf_event_id = evaluate_on.workflow_approval_info[:approval_groups].filter_map { |group| group[:wf_event_id] }.uniq.first
		set_gating_key(evaluate_on, wf_event_id)
	end

  def set_gating_key(evaluate_on, wf_event_id)
    return unless Account.current.parallel_approvals? && wf_event_id.present?

    workflow_event = Workflow::WorkflowEvent.find_by(id: wf_event_id, account_id: Account.current.id)
    if Account.current.er_subflows? && workflow_event.workflow.subflow?
      if evaluate_on.instance_variable_get(:@current_iteration).present? && evaluate_on.instance_variable_get(:@loop_node_id).present?
        redis_key = ::Itil::RedisKeys::LOOP_EXECUTION_LOCK % {
          account_id: Account.current.id,
          mod_type: evaluate_on.class.name.demodulize.downcase,
          mod_id: evaluate_on.display_id,
          wf_jid: Current.wf_jid,
          event_id: wf_event_id,
          loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
          current_iteration: evaluate_on.instance_variable_get(:@current_iteration),
          subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id)
        }
      else
        redis_key = ::Itil::RedisKeys::SF_EXECUTION_LOCK % {
          account_id: Account.current.id,
          mod_type: evaluate_on.class.name.demodulize.downcase,
          mod_id: evaluate_on.display_id,
          wf_jid: Current.wf_jid,
          event_id: wf_event_id,
          subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id)
        }
      end
    elsif Account.current.er_wf_loop_node? && workflow_event.workflow.loop_block?
      redis_key = ::Itil::RedisKeys::LOOP_EXECUTION_LOCK % {
        account_id: Account.current.id,
        mod_type: evaluate_on.class.name.demodulize.downcase,
        mod_id: evaluate_on.display_id,
        wf_jid: Current.wf_jid,
        event_id: wf_event_id,
        loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
        current_iteration: evaluate_on.instance_variable_get(:@current_iteration),
        subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id)
      }
    else
      redis_key = ::Itil::RedisKeys::WF_EXECUTION_LOCK % { account_id: Account.current.id, mod_type: evaluate_on.class.name.demodulize.downcase, mod_id: evaluate_on.display_id, wf_jid: Current.wf_jid, event_id: wf_event_id }
    end
    Rails.logger.info("Gating key set for account_id: #{Account.current.id} mod_id: #{evaluate_on.display_id} wf_jid: #{Current.wf_jid} event_id: #{wf_event_id} key: #{redis_key}")
    BaseRedis.set_key(redis_key, "LOCKED")
  end

  def set_parent_context_from_loop(service, context_manager, evaluate_on, result, execution_job_id)
    return unless service.safe_send(:can_trigger_parent_wf?, result)
    key = context_manager.get_trigger_event_data_key
    value = BaseRedis.get_key(key)
    Rails.logger.info("message = parent_trigger_event_context | key = #{key.inspect} | value = #{value.inspect} | class = #{self.class.name} | execution_job_id = #{execution_job_id}")
    evaluate_on.instance_variable_set(:@parent_trigger_event_context, JSON.parse(value))
  end
end
