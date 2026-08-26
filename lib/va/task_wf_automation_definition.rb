# frozen_string_literal: true
module Va::TaskWfAutomationDefinition
  @@line_separator = '<hr/>'
  TASK_PARENT = { 1 => :ticket, 2 => :problem, 3 => :change, 4 => :release }.freeze
  TASK_PARENT_INVERTED = TASK_PARENT.invert.freeze

  private

  # Update EVENT_LABELS constant in lib/activities_log/transformers/modules/event_nodes_transformer.rb
  # if any values updated here
  def task_events_def
    events = [
      [:task_action, :task, :dropdown, [ [:create, t('observer_events.created')], [:update, t('observer_events.updated')]], 1],
      [:status, :status, :dropdown, [any_status].concat(Task::Status.status_options(task_parent_entity)), 2],
      [ -1, :line_separator, nil, nil, nil],
      fetch_config('task_event_data', :workspace_id, options: { workspace_choices: workspace_choices, any: any }),
      fetch_config('agent_group', [:group_id, :group, :dropdown, [any_group, none].concat(groups), 2]),
      [:owner_id, :agent, :dropdown, [any, none].concat(workspace_agents), 2],
      [ -1, :line_separator, nil, nil, nil],
      [:due_date, :due_date, :label, nil, 0],
    ]
    events.reject(&:blank?)
  end

  def task_system_events_def
    [
      {
        name: :ola_violated,
        domtype: :label,
        choices: nil,
        type: 0
      }
    ]
  end

  # Update get_ittask_labels method in lib/activities_log/transformers/modules/condition_nodes_transformer.rb
  # if any values updated here
  def task_filters_def(filter_hash)
    filter_hash[:task] =
      [
        { name: :title, value: t('itil.task.title'), domtype: :text, operatortype: :text },
        { name: :note, value: t('itil.task.note'), domtype: :paragraph, operatortype: :text},
        { name: :subject_or_description, value:  t('itil.task.title_or_note'), domtype: :text,
          operatortype: :text },
        { name: -1, value: @@line_separator },
        { name: :status, value: t('ticket.status'), domtype: :dropdown,
          choices: Task::Status.status_options(task_parent_entity), operatortype: :multi_select_choicelist},
        fetch_config('task_filter_data', :workspace_id, options: { workspace_choices: workspace_choices, any: any }),
        { name: :owner_id, value: I18n.t('ticket.agent'), domtype: :dropdown,
          operatortype: :multi_select_choicelist, choices: [none].concat(workspace_agents) },
        fetch_config('agent_group', name: :group_id, value: CustomTranslate.by_strategy('ticket.group'), domtype: :dropdown,
          operatortype: :multi_select_object_id, choices: [none].concat(groups))
    ]
    if Account.current.workload_management_enabled?
      filter_hash[:task].concat([{ name: :planned_start_date, value: t('itil.task.planned_start_date'), domtype: :date_time, operatortype: :date, effective_domtype: :date_time },
        { name: :planned_end_date, value: t('itil.task.planned_end_date'), domtype: :date_time, operatortype: :date, effective_domtype: :date_time }])
    end
    filter_hash[:task].reject!(&:blank?)
  end

  # Update ACTION_LABELS constant method in lib/activities_log/transformers/modules/action_nodes_transformer.rb
  # if any values updated here
  def task_actions_def
    label = (task_parent_id == 1 || task_parent_id == 2) ? 'parent_due_date' : 'parent_planned_end_date'
    translated_parent_due_date = t(label, parent: Va::TaskWfAutomationDefinition::TASK_PARENT[task_parent_id].to_s.capitalize)
    due_date_choices = [[Va::Action::PARENT_DUE_BY, translated_parent_due_date]].concat(Helpdesk::SlaDetail::RESOLUTIONTIME_OPTIONS_FOR_SELECT)
    owner_id_choices = [none, get_event_performer] + workspace_agents
    due_by_translation = 'due_in_or_by'

    actions = [
      { name: :status, value: t('set_status_as'), domtype: :dropdown,
        choices: Task::Status.status_options(task_parent_entity), unique_action: true },
      fetch_config('task_action_for', :workspace_id, options: { workspace_choices: workspace_choices, any: any }),
      { name: :owner_id, value: t('ticket.assign_to_agent'), domtype: :dropdown,
        choices: owner_id_choices, unique_action: true },
      { name: :group_id, value: CustomTranslate.by_strategy('email_configs.info9'), domtype: :dropdown,
        choices: [none].concat(groups), unique_action: true },
      { name: -1, value: @@line_separator },
      send_email_to_group,
      # Set Notify Before
      { name: :notify_before, value: t('itil.task.notify_before'), domtype: :dropdown,
        choices: Itil::ItTask::NOTIFY_TIME_OPTIONS_FOR_SELECT, unique_action: true },
      # Set Due date
      { name: :due_in, value: t("itil.task.#{due_by_translation}"), domtype: :dropdown,
        choices: due_date_choices, unique_action: true },
      { name: -1, value: @@line_separator },
      { name: :send_email_to_agent, value: t('send_email_to_agent'), domtype: :email_select,
        choices: [assigned_agent, get_event_performer], type: 0 },
      trigger_webhook_action
    ]
    if Account.current.workload_management_enabled?
      actions.insert(7, *[
        { name: :planned_start_date, value: t('set_planned_start_date_as'), domtype: :date, field_type: 'custom_date', choices: [], effective_domtype: :date_time },
        { name: :planned_end_date, value: t('set_planned_end_date_as'), domtype: :date, field_type: 'custom_date', choices: [], effective_domtype: :date_time },
        { name: :planned_effort, value: t('set_planned_effort_as'), domtype: :text, choices: [], field_type: 'custom_text' }
      ])
    end
    actions.reject(&:blank?)
  end

  def send_email_to_group
    { name: :send_email_to_group, value: CustomTranslate.by_strategy('send_email_to_group'),
        domtype: :email_select, choices: [assigned_group].concat(groups) , type: 0, from_email_choices: reply_emails }
  end
end
