# frozen_string_literal: true

module PlanningFieldsHelper
  PLANNING_FIELDS = %w(planned_start_date planned_end_date planned_effort)

  def seed_planning_fields
    seed_ticket_planning_fields
    seed_problem_planning_fields
    seed_change_planning_fields
    seed_release_planning_fields
    seed_task_planning_fields
  end

  def seed_ticket_planning_fields
    account = Account.current
    return if account.ticket_fields.unscope(where: :state).where(name: PLANNING_FIELDS).present?
    ticket_field_position = account.ticket_fields.last.position
    account.ticket_fields.create(name: 'planned_start_date', label: 'Planned Start Date', label_in_portal: 'Planned Start Date', description: 'Planned Start Date', state: Helpdesk::TicketField::FIELD_STATES[:active], field_type: 'default_planned_start_date', required: 0, visible_in_portal: 0, editable_in_portal: 0, required_for_closure: 0, default: 1, position: ticket_field_position + 1)
    account.ticket_fields.create(name: 'planned_end_date', label: 'Planned End Date', label_in_portal: 'Planned End Date', description: 'Planned End Date', state: Helpdesk::TicketField::FIELD_STATES[:active], field_type: 'default_planned_end_date', required: 0, visible_in_portal: 0, editable_in_portal: 0, required_for_closure: 0, default: 1, position: ticket_field_position + 2)
    account.ticket_fields.create(name: 'planned_effort', label: 'Planned Effort', label_in_portal: 'Planned Effort', description: 'Planned Effort', state: Helpdesk::TicketField::FIELD_STATES[:active], field_type: 'default_planned_effort', required: 0, visible_in_portal: 0, editable_in_portal: 0, required_for_closure: 0, default: 1, position: ticket_field_position + 3)
    account.clear_ticket_fields_from_cache
  end

  def seed_problem_planning_fields
    account = Account.current
    return if account.problem_fields.unscope(where: :active).where(name: PLANNING_FIELDS).present?
    problem_field_position = account.problem_fields.last.position
    account.problem_fields.create(name: 'planned_start_date', label: 'Planned Start Date', description: 'Planned Start Date', active: 1, field_type: 'default_planned_start_date', position: problem_field_position + 1)
    account.problem_fields.create(name: 'planned_end_date', label: 'Planned End Date', description: 'Planned End Date', active: 1, field_type: 'default_planned_end_date', position: problem_field_position + 2)
    account.problem_fields.create(name: 'planned_effort', label: 'Planned Effort', description: 'Planned Effort', active: 1, field_type: 'default_planned_effort', position: problem_field_position + 3)
    account.clear_problem_fields_from_cache
  end

  def seed_change_planning_fields
    account = Account.current
    return if account.change_fields.unscope(where: :active).find_by(name: 'planned_effort').present?
    change_field_position = account.change_fields.last.position
    account.change_fields.create(name: 'planned_effort', label: 'Planned Effort', description: 'Planned Effort', active: 1, field_type: 'default_planned_effort', position: change_field_position + 1)
    account.clear_change_fields_from_cache
  end

  def seed_release_planning_fields
    account = Account.current
    return if account.release_fields.unscope(where: :active).find_by(name: 'planned_effort').present?
    release_field_position = account.release_fields.last.position
    account.release_fields.create(name: 'planned_effort', label: 'Planned Effort', description: 'Planned Effort', active: 1, field_type: 'default_planned_effort', position: release_field_position + 1)
    account.clear_release_fields_from_cache
  end

  def seed_task_planning_fields
    planned_fields = [ { label: 'Planned Start Date', name: 'planned_start_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, field_options: { required_for_create: false, required_for_closure: false } },
                     { label: 'Planned End Date', name: 'planned_end_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, field_options: { required_for_create: false, required_for_closure: false } },
                     { label: 'Planned Effort', name: 'planned_effort', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, field_options: { required_for_create: false, required_for_closure: false } }
                    ]

    # insert task form fields
    %w[Ticket Problem Change Release].each do |mod|
      it_task_form = Account.current.service_forms.find_by(name: "#{mod} Task Form")
      next if it_task_form.blank?
      planned_fields.each do |field|
        next if it_task_form.find_field_by(:name, field[:name]).present?
        it_task_form.create_field(field)
      end
    end
  end
end
