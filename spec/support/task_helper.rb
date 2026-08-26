module TaskHelper

  def create_task(params = {})
    test_task = FactoryBot.build(
      :itil_task,
      source: params[:source],
      title: params[:title],
      taskable_id: params[:taskable_id] || params[:ticket_id],
      taskable_type: params[:taskable_type] || 'Helpdesk::Ticket',
      taskable_display_id: params[:taskable_display_id],
      status: params[:status],
      created_at: params[:created_at],
      group_id: params[:group_id],
      owner_id: params[:owner_id],
      user_id: params[:user_id],
      account_id: @account.id,
      planned_start_date: params[:planned_start_date],
      planned_end_date: params[:planned_end_date],
      planned_effort: params[:planned_effort],
      sync_wlm: params[:sync_wlm]
    )
    test_task.description = params[:description] if params[:description]
    # `save_task` method signature varies (and is currently conflicting) due to VA modules.
    # For specs that just need a persisted task record, use plain persistence.
    test_task.save!(validate: false)

    if params[:custom_fields].present?
      form_fields = Account.current&.ticket_task_form&.fields
      params[:custom_fields].each do |field_name, value|
        field_def = form_fields&.find do |field|
          (field.respond_to?(:[]) ? field['name'] : field.name).to_s == field_name.to_s
        end
        column_name = field_def && (field_def.respond_to?(:[]) ? field_def['column_name'] : field_def.column_name)
        next if column_name.blank?

        test_task.flexifield.public_send("#{column_name}=", value)
      end
      test_task.save!(validate: false)
    end
    test_task
  end

  def create_task_custom_statuses(mod, account = Account.current)
    # custom statuses will be created from ID-11
    custom_statuses = [{ id: 11, value: 'Ola enabled status', position: 4, custom: true, editable: true, choice_options: { ola_timer: 'true', deleted: 'false'}},
                       { id: 12, value: 'Ola disabled status', position: 5, custom: true, editable: true, choice_options: { ola_timer: 'false', deleted: 'false'}},
                       { id: 13, value: 'Ola enabled deleted status', position: 6, custom: true, editable: true, choice_options: { ola_timer: 'true', deleted: 'true'}},
                       { id: 14, value: 'Ola disabled deleted status', position: 7, custom: true, editable: true, choice_options: { ola_timer: 'false', deleted: 'true'}}]
    task_fields = Account.current.send("#{mod}_task_form").fields.as_json
    task_fields.detect { |field|  field['name'] == 'status' }['choices'] += custom_statuses
    account.send("#{mod}_task_form").update({fields: task_fields })
    account.clear_task_fields_from_cache(mod)
  end

  def reorder_params(predecessor, successor)
    reorder_params = {}
    reorder_params[:predecessor] = { stack_rank: predecessor.stack_rank, task_id: predecessor.display_id } if predecessor
    reorder_params[:successor] = { stack_rank: successor.stack_rank, task_id: successor.display_id } if successor
    reorder_params
  end

  def create_task_dependency(taskable, dependency_type)
    task_dependency = Itil::ItTaskDependency.find_or_initialize_by(taskable: taskable)
    task_dependency.dependency_type = dependency_type
    task_dependency.save
  end
end
