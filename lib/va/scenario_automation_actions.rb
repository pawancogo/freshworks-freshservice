module Va::ScenarioAutomationActions
	ACTION_PRIVILEGE = {  
    priority: :edit_ticket_properties,
    ticket_type: :edit_ticket_properties,
    status: :edit_ticket_properties,
    responder_id: :edit_ticket_properties,
    group_id: :edit_ticket_properties,
    send_email_to_group: :reply_ticket,
    send_email_to_agent: :reply_ticket,
    send_email_to_requester: :reply_ticket,
    delete_ticket: :delete_ticket,
    department_id: :edit_ticket_properties,
    add_task: :manage_ticket_tasks,
    send_approval_mail: :manage_tickets
  }

    ##Execution activities temporary storage hack starts here

  module ClassMethods

	  def initialize_activities
	    Thread.current[:scenario_action_log] = []
	  end
	  
	  def activities
	    Thread.current[:scenario_action_log]
	  end
	  
	  def clear_activities
	    Thread.current[:scenario_action_log] = nil
	  end
  end
  ##Execution activities temporary storage hack ends here

  KEY_ACTIVITIES = {
    priority: Proc.new {|value| TicketConstants.priority_list[value.to_i]},
		status: Proc.new {|value| Helpdesk::TicketStatus.status_names_by_key(Account.current)[value.to_i]},
		ticket_type: Proc.new {|value| value},
		urgency: Proc.new {|value| TicketConstants.urgency_list[value.to_i]},
		impact: Proc.new {|value| TicketConstants.impact_list[value.to_i]}
	}

  def add_activity_with_itil(msg = nil)
    RuleEngine::Action.initialize_activities if Thread.current[:scenario_action_log].blank?
    Thread.current[:scenario_action_log] <<  (msg.nil? ? property_message(action_key.to_sym) : msg).html_safe
  end

  def property_message(act_key)
    field_custom_label = Helpdesk::TicketField.customised_labels_for_default_fields
  	if KEY_ACTIVITIES.key?(act_key)
  		val = KEY_ACTIVITIES[act_key]
  		return I18n.t('automations.actions_list.activity_custom', key: field_custom_label[act_key] || act_key.to_s.humanize(), value: val.is_a?(Proc) ? val.call(value) : val )
  	else
  		return I18n.t('automations.actions_list.activity_default', key: act_key.to_s.humanize(), value: value )
  	end
  end

end
