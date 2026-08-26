# frozen_string_literal: true
module Va::Observer::TaskWorkflowUtil
  include Va::Observer::Util

  def process_wf_after_create
    LoadBalancedSidekiqWorker.enqueue(Workflow::ProcessExecution, filter_events)
  end
  alias_method :process_wf_after_update, :process_wf_after_create

  TASK_EVENTS = [:title, :description, :status, :group_id, :owner_id, :notify_before, :due_date, :workspace_id, :ola_violated].freeze

  # Filter model changes
  def filter_event(filtered, change_key, change_value)
    module_name = find_module_name
    (TASK_EVENTS.include?(change_key) || custom_events(module_name.downcase).include?(change_key)) ? filtered.merge!({change_key => change_value}) : filtered
  end

  # Prepare data for Worker
  def filter_events
    # Set User_id when Task created/updated from Parent Entity Workflow
    if transaction_include_any_action?([:create])
      { current_events: { task_action: :create }, mod_id: id, user_id: doer_id, mod_class: self.class.name.freeze,
       acts_as_tenant: true, account_id: Account.current.id, current_transaction: :create, portal_id: Portal.current&.id,
       wf_event_trigger_ids: Current.wf_event_trigger_ids,
        system_trigger: system_trigger? }
    elsif transaction_include_any_action?([:update])
      (@observer_changes || {}).merge!({ task_action: :update })
      user_id = system_user_id if system_trigger?
      user_id ||= User.current&.id
      { current_events: @observer_changes, mod_id: id, user_id: user_id, mod_class: self.class.name.freeze,
       acts_as_tenant: true, account_id: Account.current.id, current_transaction: :update, portal_id: Portal.current&.id,
       wf_event_trigger_ids: Current.wf_event_trigger_ids, system_trigger: system_trigger? }
    end
  end

  def can_process_wf_after_create?
    return false unless Account.current.workflow_feature_enabled?
    # Check only user present
    user_present?(WORKFLOW)
  end

  def can_process_wf_after_update?
    return false if journey_task?
    return false if via_ws_migration_tool? # Do not process workflow events if the task is being updated via workspace migration tool
    return false unless Account.current.workflow_feature_enabled? && user_present?
    return false if is_dependent_task
    @observer_changes = model_changes.inject({}) { |filtered, (change_key, change_value)| filter_event filtered, change_key, change_value }
    return false if @observer_changes.blank?
    true
  end

  # Return TRUE when Task created from Parent Entity Workflow
  def set_current_user
    User.find_by(id: doer_id)
  end

  def doer_id
    return User.current.id if User.current
    # Task created from Parent entity action
    return Thread.current[:observer_doer_id] if through_automator?(taskable_id)
    # Task created from Associated Child Ticket action
    return Thread.current[:observer_doer_id] if taskable.is_a?(Helpdesk::Ticket) && through_automator?(taskable.major_ticket&.id)
    # System trigger case, when task is created by system in task parent entity
    return system_user_id if system_trigger?
  end

  def find_module_name
    taskable_type.demodulize.to_sym
  end

  def custom_events(module_name)
    task_form = "#{module_name}_task_form"
    @cust_events = Account.current.send(task_form).event_fields.each_with_object([]) do |md, col_name|
      col_name << md.column_name.to_sym unless md.column_name == nil
    end
  end
end
