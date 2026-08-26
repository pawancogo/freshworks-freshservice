module Va::Observer::Util

	include Va::Observer::Constants
	include Va::Util
	include Va::Observer::MetaData

  def blocked?
  	return false if workflow_event.present? && workflow_event.approval_event? && non_blocking_approval_enabled? && !Account.current.parallel_approvals?

    wf_event_id.present? || Current.wf_locked || approval_instance_check?
  end

  def non_blocking_approval_enabled?
    Account.current.er_nonblocking_approvals?
  end

  def approval_instance_check?
    evaluate_on_obj = is_a?(Itil::ItTask) ? taskable : self
    return false unless [Helpdesk::Ticket, Itil::Change].include?(evaluate_on_obj.class)

    !evaluate_on_obj.workflow_approval_info.nil?
  end

	# Fetch Webrequest/Orchestration event.
	def web_orch_event
		Workflow::WorkflowEvent.find_by(id: Current.wf_locked, account_id: Account.current.id)
	end

	private

  def trigger_system_workflow_event(**options)
		Rails.logger.info("Triggering system workflow for #{self.class.name} with ID: #{id} and model_changes: #{model_changes.inspect}")
    LoadBalancedSidekiqWorker.enqueue(Workflow::ProcessExecution, {
      current_events: model_changes,
      mod_id: id,
      mod_class: self.class.name,
      current_transaction: options[:current_transaction],
      acts_as_tenant: true,
      user_id: system_user_id,
      account_id: Account.current.id,
      portal_id: Portal.current&.id,
      wf_event_trigger_ids: Current.wf_event_trigger_ids,
      system_trigger: system_trigger?,
      system_event: true
    })
  end

	def user_present?(automator=nil)
		user_current = User.current || set_current_user
    	observer_condition = @model_changes && (user_current || system_trigger? || is_a?(SurveyResult)) && !zendesk_import?
    	observer_condition = observer_condition && !freshdesk_webhook?  unless automator.eql?(WORKFLOW) && transaction_include_any_action?([:create])
    	Rails.logger.debug "INSIDE user_present? for object: #{self.inspect} observer_condition: #{observer_condition}..model_changes:#{@model_changes.inspect}..current_user: #{user_current.inspect}"
		  observer_condition
	end

	def filter_observer_events
		return if Account.current.workflow_enabled? || Account.current.dispatcher_observer_disabled?
		observer_changes = @model_changes.inject({}) do |filtered, (change_key, change_value)| 
												filter_event filtered, change_key, change_value  end
		observer_changes.update(self.note_observer_changes) if self.is_a?(Helpdesk::Ticket) && self.note_observer_changes
		send_events(observer_changes) unless observer_changes.blank? 
	end

	def filter_event filtered, change_key, change_value
			  ( TICKET_EVENTS.include?( change_key ) ||
				Account.current.event_flexifields_with_ticket_fields_from_cache.map(&:flexifield_name).map(&:to_sym).include?(change_key)
					) ? filtered.merge!({change_key => change_value}) : filtered
			 				
	end

	def send_events observer_changes
		    observer_changes.merge! ticket_event observer_changes
			doer_id = fetch_doer_id
			evaluate_on_id = self.send FETCH_EVALUATE_ON_ID[self.class.name]
			SidekiqWorker.enqueue(Admin::Observer::TicketWorker,
								{ :doer_id => doer_id, :module_id => evaluate_on_id, 
									:current_events => observer_changes})
    end

    def fetch_doer_id
    	return fetch_performer if system_trigger?
    	self.class == Helpdesk::Ticket ? 
    		Thread.current[:observer_doer_id] || User.current.id : self.send(FETCH_DOER_ID[self.class.name])
    end

	def current_context
		workspace
	end

	def system_user_id
		Account.current.system_user_from_cache.id
	end

	def fetch_performer
		changed_by_observer ? Thread.current[:observer_doer_id] : system_user_id
	end

	def system_trigger?
		Account.current.system_trigger_workflow_enabled? && Current.wf_process_id && Thread.current[:observer_type]&.to_s == RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]
	end
end