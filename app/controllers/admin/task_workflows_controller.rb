# frozen_string_literal: true
class Admin::TaskWorkflowsController < Admin::WorkflowsController
  before_action :validate_task_parent, only: [:create, :create_workload_workflow]
  before_action :itil_modules_feature_check, only: [:update, :edit, :show, :activate_deactivate,
    :clone_workflow, :publish, :destroy, :event, :node, :node_info, :delete_event, :delete_node,
    :toggle_condition]

  layout false

  def create_special_node
    super
  end

  private

  def subflows(filtered_subflows)
    # For a task subflow to be stitched in workflow, the module type should match and the task_parent_id in additional_config should match the workflow's task_parent_id.
    filtered_subflows.where("additional_config LIKE '%task_parent_id: #{@workflow.additional_config[:task_parent_id]}%'")
  end

  def fetch_global_subflows
    subflows(super)
  end

  def fetch_workspace_subflows
    subflows(super)
  end

  def module_subflows_scope(ids, exclude_ids)
    subflows(super(ids, exclude_ids))
  end

  def scoper
    current_account.features?(:itil_modules) ?
      super : super.where('additional_config LIKE ?', "%task_parent_id: #{Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket]}%")
  end

  def reorder_scoper
    scoper
  end

  def module_type
    return task_parent_entity if for_associated_parent_entity?
    :task
  end

  def module_scope_name
    'ittask_workflows'
  end

  def scheduled_wf_human_name
    'scheduled task automator'
  end

  def event_based_wf_human_name
    'task automator'
  end

  def get_filters
    # Load filter for Task
    filters = filter_list
    # Fetch filters for Parent entity
    fetch_for_parent_entity do
      parent_entity_filters = filter_list
      filters[task_parent_entity] = parent_entity_filters[task_parent_entity]
      # For msp account, workspace filters will add here.
      filters['workspace'] = parent_entity_filters['workspace'] if parent_entity_filters['workspace'].present?
      # Remove freddy_suggestion from Ticket conditions
      filters[task_parent_entity].reject! { |cond| cond[:name].eql?(:freddy_suggestion) } if task_parent?(:ticket)
    end
    filters
  end

  def wf_params_hash
    result = {}
    params_hsh = {
      events: events_list,
      actions: actions_list,
      conditions: get_filters,
      associated_dropdown: target_actions,
      placeholders: wf_placeholders,
      task_parent_entity: task_parent_entity,
      placeholder_dropdown: associate_placeholders,
      workspace_data: { current: Workspace.current.try(:display_id), global: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    }
    fetch_for_parent_entity do
      params_hsh[:associated_actions] = actions_list
    end
    result = super(params_hsh)
    result
  end

  def target_actions
    # Overridden
    { task: [
        { name: 'task', value:  t('breadcrumb.task_singular'), privilege: current_user.privilege?(:manage_ticket_tasks) },
        { name: 'parent_ticket', value: t('breadcrumb.parent_ticket_singular'), privilege: current_user.privilege?(:manage_tickets), condition: task_parent?(:ticket) },
        { name: 'parent_problem', value: t('breadcrumb.parent_problem_singular'), privilege: current_user.privilege?(:edit_problems) || current_user.privilege?(:manage_problems), condition: task_parent?(:problem) },
        { name: 'parent_change', value: t('breadcrumb.parent_change_singular'), privilege: current_user.privilege?(:edit_changes) || current_user.privilege?(:manage_changes), condition: task_parent?(:change) },
        { name: 'parent_release', value: t('breadcrumb.parent_release_singular'), privilege: current_user.privilege?(:edit_releases) || current_user.privilege?(:manage_releases), condition: task_parent?(:release) },
      ].select { |filter| filter.fetch(:condition, true) }
    }
  end

  def associate_placeholders
    # Overridden
    super.merge({ task: [
        { name: 'task', value: t('breadcrumb.task_singular') },
        { name: "parent_#{task_parent_entity}", value: t("breadcrumb.parent_#{task_parent_entity}_singular") }
      ]
    })
  end

  # rubocop:disable Metrics/AbcSize
  def add_custom_events(event_hash)
    # Overridden
    special_cases = [any, none]
    cf = task_custom_fields
    unless cf.blank?
      event_hash.push({ name: -1, value: Va::WfAutomationDefinition::LINE_SEPARATOR })
      cf.each do |field|
        field_label = field.translated_label
        if field.dom_type.in?(UPDATED_DOM_TYPE)
          value = RailsFullSanitizer.sanitize("#{field_label} #{t('event.updated')}")
          choices = nil
          type = 0
        else
          value = RailsFullSanitizer.sanitize("#{field_label} #{field.field_type.eql?(:custom_checkbox) ? t('event.is') : t('event.updated')}")
          choices = task_choices(field, special_cases)
          type = field.field_type.eql?(:custom_checkbox) ? 1 : 2
        end
        event_hash.push({
          name: field.column_name, value: value,
          field_type: field.field_type, domtype: field.dom_type,
          choices: choices,
          type: type
        })
      end
    end
    event_hash
  end

  def add_custom_filters(filter_hash)
    # Overridden
    # Load custom filter conditions only for Parent entity
    return super(filter_hash) if for_associated_parent_entity?
    special_case = [none]
    # date fields are not supported for event nodes in task mode
    cf = task_custom_fields(true)
    return filter_hash if cf.blank?
    filter_hash.push({ name: -1, value: Va::WfAutomationDefinition::LINE_SEPARATOR })
    cf.each do |field|
      field_label = field.translated_label
      dom_type = field.dom_type
      choices = task_choices(field, special_case)
      cond_data = {
        name: field.name, value: RailsFullSanitizer.sanitize(field_label), field_type: field.field_type,
          domtype: dom_type, choices: choices, action: :set_custom_field,
          operatortype: Va::Constants::CF_WF_OPERATOR_TYPES.fetch(field.field_type.to_s, 'text')
      }
      cond_data[:effective_domtype] = field.date_only? ? 'date' : 'date_time' if dom_type == 'date'
      filter_hash.push(cond_data)
    end
    filter_hash
  end

  def add_custom_actions(action_hash)
    # Overridden
    # Load custom actions only for Parent entity
    return super(action_hash) if for_associated_parent_entity?
    special_case = [none]
    # date fields are not supported for event nodes in task mode
    cf = task_custom_fields(true)
    unless cf.blank?
      action_hash.push({ name: -1, value: Va::WfAutomationDefinition::LINE_SEPARATOR })
      cf.each do |field|
        field_label = field.translated_label
        dom_type = field.dom_type
        choices = task_choices(field, special_case)
        action_data = {
          name: field.name,
          field_type: field.field_type,
          value: t('set_field_label_as', custom_field_name: RailsFullSanitizer.sanitize(field_label)),
          domtype: dom_type,
          choices: choices,
          action: 'set_custom_field',
          handler: dom_type,
          unique_action: true
        }
        action_data[:effective_domtype] = field.date_only? ? 'date' : 'date_time' if dom_type == 'date'
        action_hash.push(action_data)
      end
    end
    action_hash
  end

  def task_choices(field, special_cases)
    special_cases + field.choices.collect { |c| [c.id, c.translated_value] }
  end

  # we can directly call filter fields and event fields from the method while removing wf_exp_node
  def task_custom_fields(with_date = false)
    task_form = current_account.safe_send("#{task_parent_entity}_task_form")
    with_date ? task_form.filter_fields : task_form.event_fields
  end

  def for_associated_parent_entity?
    @for_associated_parent ? true : false
  end

  def fetch_for_parent_entity
    # Set Module type as parent entity. Then load filters and actions for parent entity
    @for_associated_parent = task_parent_entity
    yield
  ensure
    @for_associated_parent = nil
  end

  def task_parent?(parent)
    task_parent_entity == parent
  end

  def task_parent_entity
    @task_parent_entity ||= Va::TaskWfAutomationDefinition::TASK_PARENT[task_parent_id]
  end

  def task_parent_id
    load_workflow.additional_config[:task_parent_id]
  end

  def validate_task_parent
    params[:task_parent_id] = params[:task_parent_id].to_i
    params[:task_parent_id] = Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket] unless Va::TaskWfAutomationDefinition::TASK_PARENT[params[:task_parent_id]]
    # Feature check, if Workflow is created for PCR
    requires_feature :itil_modules unless params[:task_parent_id] == Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket]
  end

  def itil_modules_feature_check
    requires_feature(:itil_modules) if Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket] != task_parent_id
  end

  def wf_placeholders
    super(@task_parent_entity.to_s)
  end
end
