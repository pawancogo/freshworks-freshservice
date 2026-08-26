module Va::Observer::TicketWorkflowUtil
	include Va::Observer::Constants
	include Va::Observer::Util

	def process_wf_after_create
		LoadBalancedSidekiqWorker.enqueue(Workflow::ProcessExecution, filter_events)
	end
	alias_method :process_wf_after_update, :process_wf_after_create

	def filter_events
		if transaction_include_any_action?([:create])
			events = Va::Observer::Constants.const_get("#{self.ticket_type.parameterize('_').upcase}_CREATED")
			generate_filter_hash.tap do |hsh|
				hsh[:current_events] = events
				hsh[:current_transaction] = :create
				hsh[:mod_id] = id
				hsh[:mod_display_id] = display_id
				hsh[:user_id] = User.current.try(:id) || requester_id
				hsh[:ia_trigger] = should_trigger_intelligent_assignment?
			end
		elsif transaction_include_any_action?([:update])
			(@observer_changes || {}).merge! ticket_event @observer_changes
			evaluate_on_id = self.send FETCH_EVALUATE_ON_ID[self.class.name]
			generate_filter_hash.tap do |hsh|
				hsh[:current_events] = @observer_changes
				hsh[:current_transaction] = :update
				hsh[:mod_id] = evaluate_on_id
				hsh[:mod_display_id] = display_id
				hsh[:user_id] = fetch_doer_id
				hsh[:ia_trigger] = should_trigger_intelligent_assignment?
			end
		end
	end

	def can_process_wf_after_update?
			return false if Current::StatusPage.fst_data_migration? # Do not process workflow events if the ticket is being updated via freshstatus migration
			return false if via_ws_migration_tool? # Do not process workflow events if the ticket is being updated via workspace migration tool
			return false unless user_present? and Account.current.workflow_feature_enabled?
    	return false if save_metadata
    	@observer_changes = read_metadata.inject({}) do |filtered, (change_key, change_value)|
    		filter_event filtered, change_key, change_value
		end
		# fix FS-225516: checkbox value is nil if not selected
		@observer_changes.each do |type, value|
			type.to_s.include?('boolean') && value[1].nil? && (@observer_changes[type] = [value[0], false])
		 end
		@observer_changes.update(self.note_observer_changes) if self.note_observer_changes
		return 	false if @observer_changes.blank?
		true
	end

	def enqueue_special_workflow_job
		event_params = { current_events: Va::Observer::Constants::SERVICE_REQUEST_CREATED, mod_id: id, user_id: User.current.try(:id) || requester_id, mod_class: "Helpdesk::Ticket".freeze,
										acts_as_tenant: true, account_id: Account.current.id, current_transaction: :create, portal_id: Portal.current&.id, wf_event_trigger_ids: Current.wf_event_trigger_ids }
		LoadBalancedSidekiqWorker.enqueue(Workflow::ProcessExecution, event_params)
	end

	def can_process_wf_after_create?
		return false unless Account.current.workflow_feature_enabled?
		return false if Current::StatusPage.fst_data_migration? # Do not process workflow events if the ticket is being created via freshstatus migration
		if Current.parent_tkt_id.present? && Current.parent_tkt_id.eql?(id)
			Rails.logger.debug("can_process_wf_after_create? returned false for id- #{Current.parent_tkt_id}")
			return false
		end
		# For tickets with successor ticket, wf will be trigger via ticket_mappings
		# as the successor tickets aren't available now
		return false if Current.has_successor_tickets == true
		!import_id && !(self.spam? || self.deleted?)
	end

	private

	def generate_filter_hash
		{
				mod_class: "Helpdesk::Ticket".freeze,
				acts_as_tenant: true,
				account_id: Account.current.id,
				portal_id: Portal.current&.id ,
				wf_event_trigger_ids: Current.wf_event_trigger_ids,
				system_trigger: system_trigger?
		}.tap do |filter_hash|
			filter_hash[:wf_for_system_actions] = true if Current::Ams.ams_triggered?
		end
	end

	def should_trigger_intelligent_assignment?
		return false unless transaction_include_any_action?([:create]) || @model_changes&.key?(:group_id)
		return false unless group&.intelligent_assignment_enabled?
		return false if changed_by_observer || oncall_ticket?

		true
	end
end
