# frozen_string_literal: true

module PlanningFieldsHelperMethods
  PLANNING_FIELDS = %w(planned_start_date planned_end_date planned_effort)

  def update_planning_fields_state(state)

    # update ticket fields
    account.ticket_fields.unscope(where: :state).where(name: PLANNING_FIELDS).each do |field|
      field.update(state: Helpdesk::TicketField::FIELD_STATES[ticket_state(state)])
    end

    # update problem fields
    account.problem_fields.unscope(where: :active).where(name: PLANNING_FIELDS).each do |field|
      field.update(active: state)
    end

    # update change fields
    account.change_fields.unscope(where: :active).find_by(name: 'planned_effort').update(active: state)

    # update release fields
    account.release_fields.unscope(where: :active).find_by(name: 'planned_effort').update(active: state)

    # update task fields
    update_task_planning_fields(state)

    # Clear field caches for all modules
    clear_field_caches
  end

  def update_task_planning_fields(state)
    account = Account.current
    %w[ticket problem change release].each do |mod|
      it_task_form = account.send("#{mod}_task_form".to_sym)
      next if it_task_form.blank?
      it_task_form.update_fields_visibility(PLANNING_FIELDS, state)
    end
  end

  def ticket_state(state)
    state ? :active : :inactive
  end

  def clear_field_caches
    account = Account.current
    %i[ticket problem change release].each do |mod_name|
      account.safe_send("clear_#{mod_name}_fields_from_cache")
    end
    clear_workspace_field_caches
  end

  def clear_workspace_field_caches
    account = Account.current
    global_workspace = account.global_workspace_from_cache
    global_workspace.clear_ticket_fields_from_cache
    Cache::Memcache::Workspace.clear_field_caches(account_id: account.id, entity: 'Helpdesk::TicketField', workspace_id: global_workspace.display_id)

    %i[problem change release].each do |mod_name|
      global_workspace.safe_send("clear_#{mod_name}_fields_from_cache")
      Cache::Memcache::Workspace.clear_field_caches(account_id: account.id, entity: "Itil::#{mod_name.capitalize}Field", workspace_id: global_workspace.display_id)
    end
  end
end
