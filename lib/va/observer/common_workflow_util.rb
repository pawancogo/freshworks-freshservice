# frozen_string_literal: true

module Va::Observer::CommonWorkflowUtil
	include Va::Observer::Constants
	include Va::Observer::Util


	#included from other models like note, time_sheet, survey_result etc
	
	def enqueue_workflow_job
		return unless user_present?(WORKFLOW) && Account.current.workflow_feature_enabled?
		return if @model_changes.blank? 
		m_changes = @model_changes.inject({}) { |filtered, (change_key, change_value)|
								Va::Observer::Constants::TICKET_EVENTS.include?(change_key) ? filtered.merge!({change_key => change_value}) : filtered
							}
		evaluate_on_id = self.send Va::Observer::Constants::FETCH_EVALUATE_ON_ID[self.class.name]
		doer_id = system_user_id if system_trigger?
		doer_id ||= safe_send(Va::Observer::Constants::FETCH_DOER_ID[self.class.name])
		enqueue_ticket_worker(m_changes, evaluate_on_id, doer_id, 'Helpdesk::Ticket'.freeze)
	end

	def enqueue_ticket_worker(events_params, evaluate_on_id, doer_id, mod)
		return if events_params.blank?

		wf_params = {
			current_events: events_params,
			mod_id: evaluate_on_id,
			user_id: doer_id,
			mod_class: mod,
			acts_as_tenant: true,
			account_id: Account.current.id,
			portal_id: Portal.current&.id,
			wf_event_trigger_ids: Current.wf_event_trigger_ids,
			system_trigger: system_trigger?
		}
		wf_params[:current_transaction] = transaction_action if Account.current.er_wf_loop_fix?
		LoadBalancedSidekiqWorker.enqueue(Workflow::ProcessExecution, wf_params)
	end

	def transaction_action
		if transaction_include_any_action?([:create])
			:create
		elsif transaction_include_any_action?([:update])
			:update
		end
	end

	def enqueue_itil_workflow_job
		return unless user_present?(WORKFLOW) && Account.current.workflow_feature_enabled?
		return if @model_changes.blank?
		class_name = self.class.name.demodulize.to_sym
        module_name = find_module_name(class_name)
		m_changes = @model_changes.inject({}) { |filtered, (change_key, change_value)|
								Va::Observer::Constants::ITIL_EVENTS.include?(change_key) ? filtered.merge!({change_key => change_value}) : filtered
							}
		(m_changes || {}).merge! Va::Observer::ItilObserverUtil::PROBLEM_ARTICLE_EVENTS[self.article.art_type] if class_name == :ProblemArticle
		doer_id = system_user_id if system_trigger?
		doer_id ||= (User.current && User.current.id) || Thread.current[:observer_doer_id]
		evaluate_on_id = self.send("#{Va::Observer::ItilObserverUtil::EVENT_MODULE[class_name].downcase}_id")
		return if m_changes.blank?
		wf_params = {
			current_events: m_changes,
			mod_id: evaluate_on_id,
			user_id: doer_id,
			mod_class: "Itil::#{module_name}",
			acts_as_tenant: true,
			account_id: Account.current.id,
			portal_id: Portal.current&.id,
			wf_event_trigger_ids:  Current.wf_event_trigger_ids,
			system_trigger: system_trigger?
		}
		wf_params[:current_transaction] = transaction_action if Account.current.er_wf_loop_fix?
        wf_params[:wf_for_system_actions] = ( cmdb_request? && added_by_impacted_service_analyser?)
		LoadBalancedSidekiqWorker.enqueue(Workflow::ProcessExecution, wf_params)
	end

  def cmdb_request?
    Account.current.itam_powered_from_device42? ? is_a?(Itam::Cmdb::Request) : is_a?(Cmdb::Request)
  end
end
