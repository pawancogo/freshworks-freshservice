module Va::Observer::ItilWorkflowUtil
	include Va::Observer::Constants
	include Va::Observer::Util

	def process_wf_after_create
		LoadBalancedSidekiqWorker.enqueue(Workflow::ProcessExecution, filter_events)
	end
	alias_method :process_wf_after_update, :process_wf_after_create

	def filter_events
		if transaction_include_any_action?([:create])
			{current_events: {itil_action: :create}, mod_id: self.id, user_id: User.current.try(:id), mod_class: self.class.name.freeze, 
				acts_as_tenant: true, account_id: Account.current.id, current_transaction: :create, portal_id: Portal.current&.id, wf_event_trigger_ids: Current.wf_event_trigger_ids, system_trigger: system_trigger? }
		elsif transaction_include_any_action?([:update])
			(@observer_changes || {}).merge!(itil_update_events) if is_a?(Itil::Change) && !@observer_changes.key?(:approval_status)
			doer_id = fetch_performer if system_trigger?
			doer_id ||= (User.current && User.current.id) || Thread.current[:observer_doer_id] || status_approval.member_id
			{ current_events: @observer_changes, mod_id: id, user_id: doer_id, mod_class: self.class.name.freeze,
				acts_as_tenant: true, account_id: Account.current.id, current_transaction: :update, portal_id: Portal.current&.id,
				wf_event_trigger_ids: Current.wf_event_trigger_ids, system_trigger: system_trigger? }
		end
	end

	def can_process_wf_after_update?
    	return false unless user_present? and Account.current.workflow_feature_enabled?
			return false if Current::StatusPage.fst_data_migration?
			return false if save_metadata
			return false if skip_workflow_execution?
    	@observer_changes = read_metadata.inject({}) do |filtered, (change_key, change_value)|
    		filter_event filtered, change_key, change_value
		end
		return 	false if @observer_changes.blank?
		true
	end

	def can_process_wf_after_create?
		return false unless Account.current.workflow_feature_enabled?
		return false if Current::StatusPage.fst_data_migration?

		user_present?(WORKFLOW)
	end

	def skip_workflow_execution?
		false
	end
end
