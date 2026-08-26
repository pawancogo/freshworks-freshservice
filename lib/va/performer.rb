class Va::Performer < RuleEngine::Performer

  def matches?(doer, obj)
    if Account.current.system_trigger_workflow_enabled? && doer.nil?
      Rails.logger.info("Doer not present in Performer matches  - #{obj.id} - #{obj.class.name}")
      return false
    end
    return false if type == PERFORMER_LIST_BY_KEY[:excluded_agent] && customer_performed?(doer, obj)
    return false unless validate_actor(doer, obj)
    members.nil? ? true : (check_members doer, obj)
  end

  private
   
  def validate_actor(doer, obj)
  	user_performed?(doer, obj) || system_performed?(doer)
  end

  def user_performed?(doer, obj)
    return false if system_action(doer)
    return true if type == PERFORMER_LIST_BY_KEY[:anyone] || type == PERFORMER_LIST_BY_KEY[:excluded_agent]
    safe_send("#{PERFORMER_LIST_BY_VALUE[type]}_performed?", doer, obj)
  end

  def in_custom_list? doer, obj
  	return true if ((members.include? CUSTOM_LIST[:assigned_agent]) && doer == obj.responder)
  	members.include? doer.id
  end

  def agent_performed?(user, obj)
    user.agent? && !agent_as_requester?(user.id, obj)
  end

  def customer_performed?(user, obj)
    user.customer? || agent_as_requester?(user.id, obj)
  end

  def agent_as_requester?(user_id, obj)
    obj.requester_id == user_id && obj.requester.agent?
  end

  def system_event_performed?(doer, _obj)
    Account.current.er_system_events? && doer.system_user?
  end

  def system_performed?(user)
    return false unless system_type&.include?(SYSTEM_PERFORMER_LIST[:event_workflows])
    Account.current.system_trigger_workflow_enabled? && user.system_user? && Current.wf_process_id && Thread.current[:observer_type] == SYSTEM_PERFORMER_LIST[:event_workflows]
  end

  def system_action(doer)
    Account.current.system_trigger_workflow_enabled? && (type.nil? || (Thread.current[:observer_type] == SYSTEM_PERFORMER_LIST[:event_workflows] && doer.system_user?))
  end
end