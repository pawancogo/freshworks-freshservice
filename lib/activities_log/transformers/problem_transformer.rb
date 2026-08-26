# frozen_string_literal: true

class ActivitiesLog::Transformers::ProblemTransformer < ActivitiesLog::Transformers::ActivityTransformer
  include ActivitiesLog::Transformers::ActivityTransformerHelper

  include ActivitiesLog::Transformers::Modules::Task
  include ActivitiesLog::Transformers::Modules::Timesheet
  include DateTimeFormatter

  MODULES = {
      'associated_ticket' => :ticket,
      'incident' => :incident,
      'change' => :change
  }.freeze

  def transform
    start_token = @response['links'].blank? ? '' : extract_start_token(@response['links'][0]['href'])
    @response = @response['data']

    parsed_activities = []
    @response.each do |activity|
      newrelic_begin_rescue do
        activity.deep_symbolize_keys!
        result = get_result activity
        next if result[:content].blank?
        parsed_activities.push(result)
      end
    end

    if parsed_activities.present? && @response.present?
      parsed_activities.last[:before_time] = @params_obj[:before]
      parsed_activities.last[:start_token] = start_token
    end

    parsed_activities
  end

  def get_result(activity)
    if activity[:actor][:type].to_i == USER_TYPE
      result = problem(activity)
    else
      result = system_changes(activity)
    end
    loop_changes = activity.dig(:content, :system_changes).is_a?(Hash) ? activity.dig(:content, :system_changes, :loop_changes) : nil
    subflow_changes = activity.dig(:content, :system_changes).is_a?(Hash) ? activity.dig(:content, :system_changes, :subflow_changes).present? : false

    process_subflow_executions(result, activity) if Account.current.er_subflows? && subflow_changes && loop_changes.blank?
    process_loop_block_executions(result, activity) if Account.current.er_wf_loop_node? && loop_changes.present?
    result[:actor] = get_actor_payload activity
    result[:agent_assumed] = true if activity[:actor][:original_user_id].to_i != 0
    result[:content] = result[:content] if result[:content]
    result[:sub_contents] = result[:sub_contents] if result[:sub_contents]
    result[:created_at] = get_current_date activity
    result[:system_executed] = true if activity[:actor][:type].to_i != USER_TYPE
    result
  end

  def get_current_date(activity)
    created_on = Time.zone.at(activity[:timestamp] / 1000.0)
    @params_obj[:api_v2] ? created_on.utc : formated_date(created_on, { include_year: true })
  end

  def get_actor_payload (activity)
    if activity[:actor][:type].to_i == USER_TYPE
      actor_payload = { id: activity[:actor][:id].to_i, name: activity[:content][:actor_name] }
      actor_payload.merge!(original_id: activity[:actor][:original_user_id].to_i, original_name: activity[:actor][:original_user_name]) if activity[:actor][:original_user_id]
      actor_payload
    else
      { id: activity[:actor][:id].to_i, name: activity[:content][:actor_name] }
    end
  end

  def system_changes(activity)
    transformed_data = {}
    transformed_objects = []

    content = get_system_workflow_content activity
    activity_object_changes = activity[:content][:system_changes][:changes]
    activity_object_changes.merge!(extract_model_changes(activity[:content][:changes], :due_by, :sla_policy, :business_calendar))
    activity_object_changes.each do |key, value|
      if subflow_or_loop_content?(key)
        transformed_objects.push(value)
        next
      end
      case key.to_sym
        when :custom_fields
          populate_custom_fields_system_activity transformed_objects, activity_object_changes, key
        when :item_category_name, :sub_category_name, :category_name
          populate_category_system_activity transformed_objects, activity_object_changes, key
        when :status, :priority, :impact
          populate_status_impact_system_activity transformed_objects, activity_object_changes, key
        when :group, :assigned_to_agent, :department
          populate_group_agent_department transformed_objects, activity_object_changes, key
        when :workspace
          transformed_objects << I18n.t("common_activities.workspace_name", content: value[:name])
        when :trigger_webhook
          transformed_objects << I18n.t('common_activities.system_changes.trigger_webhook')
        when :add_task
          populate_task_activity transformed_objects, activity_object_changes, activity, key
        when :description
          transformed_objects << I18n.t('common_activities.custom_text_fields', field_name: key.to_s.titleize)
        when :add_note
          populate_notes_system_activity transformed_objects, activity_object_changes, key
        when :status
          transformed_objects << I18n.t('common_activities.status',  content: activity_object_changes[key][:name] )
        when :send_email_to_agent, :send_email_to_group, :send_email_to_requester
          populate_email_system_activity transformed_objects, activity_object_changes, key
        when :expression
          transformed_objects.concat(transform_exp_activities(value))
        when :update_task
          next unless Account.current.er_subflows?
          transformed_objects.concat(system_task_transformer(activity, activity_object_changes[key], key))
        when :subflow_data_mismatch
          transformed_objects.push(I18n.t('common_activities.system.subflow_data_mismatch', expected: value[:args][:expected], type: value[:args][:type], key: value[:args][:key], result: value[:args][:result]))
        when :loop_invalid_collection
          transformed_objects.push(I18n.t('common_activities.system.loop_invalid_collection', node: value[:args]))
        when :timer
          status = value[:status] ? 'success' : 'failure'
          activity_key = "ticket_activities.system.#{key}_#{status}"
          node_name = formated_date(value[:node_name].in_time_zone(User.current.time_zone), {include_year: true})
          transformed_objects << I18n.t(activity_key, node_name: node_name, reason: value[:reason])
        when :due_by
          due_by_value = transform_date_value({value: value[:date_time], field_type: 'custom_date_time'}) if value.is_a?(Hash) && value.key?(:date_time)
          transformed_objects << I18n.t('problem_activities.due_by', content: bold_tag(due_by_value))
        when :planned_start_date, :planned_end_date
          formatted_date = account_format_date_in_user_time_zone(value, { include_year: true })
          transformed_objects << I18n.t("problem_activities.#{key}", content: bold_tag(formatted_date))
        when :planned_effort
          transformed_objects << I18n.t("common_activities.planned_effort", content: value)
        when :workspace_id
          transformed_objects << I18n.t('common_activities.move_problem_ws', content: activity_object_changes[key].last)
        when :add_watcher
          populate_system_subscription_activity(transformed_objects, activity_object_changes, key)
        when :sla_policy
          transformed_objects << generate_activity_with_link(activity_object_changes, key, :problem_sla_policy, 'problem_activities.sla_policy')
        when :business_calendar
          transformed_objects << generate_activity_with_link(activity_object_changes, key, :business_hour, 'problem_activities.business_calendar')
      end
    end

    populate_workflow_activity transformed_objects, activity

    transformed_data[:content] = content
    transformed_data[:sub_contents] = transformed_objects
    transformed_data
  end

  def populate_task_activity(transformed_objects, activity_object_changes, activity, key)
    # When multiple tasks been added, it will shown one after the other, after this change.
    activity_object_changes[key].each do |task|
      transformed_objects.concat(system_task_transformer(activity, task, key))
    end
  end

  def populate_group_agent_department(transformed_objects, activity_object_changes, key)
    if(key.eql?(:group))
      populate_group_system_activity transformed_objects, activity_object_changes, key
    elsif(key.eql?(:assigned_to_agent))
      populate_agent_system_activity transformed_objects, activity_object_changes, key
    elsif(key.eql?(:department))
      populate_department_system_activity transformed_objects, activity_object_changes, key
    end
  end

  def problem(activity)
    transformed_data = {}
    transformed_objects = []
    activity_object_changes = activity[:content][:changes]

    case activity[:action].to_sym
    when :problem_create
      transformed_objects << generate_problem_create_activity(activity)
      transformed_changes = generate_pblm_update_activity(activity)
      transformed_objects << transformed_changes[:content] if transformed_changes[:content].present?
      transformed_data[:sub_contents] = get_subcontents_from_change_payload transformed_changes
    when :problem_update
      transformed_changes = generate_pblm_update_activity(activity)
      populate_update_activity transformed_objects, transformed_changes
    when :task_create, :task_update
      task_content = task_transformer(activity)
      transformed_objects << task_content[:content]
      transformed_data[:sub_contents] = task_content[:sub_content] if task_content[:sub_content].presence
    when :task_delete, :task_destroy
      transformed_objects << task_transformer(activity)
    when :timesheet_delete, :timesheet_update, :timesheet_create, :timesheet_destroy
      transform_timesheets_content(activity, transformed_objects, transformed_data)
    when :itil_note_create, :itil_note_delete, :itil_note_update
      populate_note_activity transformed_objects, activity, activity_object_changes
    end

    if activity[:content][:tasks_dependency_type].present? && activity[:content][:tasks_dependency_mode].present?
      if activity[:content][:tasks_dependency_type].eql?(Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency])
        transformed_objects << I18n.t('activities_log.task.no_dependency')
      else
        transformed_objects << I18n.t('activities_log.task.finish_to_start_dependency')
        transformed_data[:sub_contents] = activity[:content][:tasks_dependency_mode].eql?(Itil::ItTaskDependency::DEPENDENCY_MODES[:default_finish_to_start]) ? [I18n.t('activities_log.task.finish_to_start_default_mode')] : [I18n.t('activities_log.task.finish_to_start_completed_mode')]
      end
    end

    transformed_data[:content] = transformed_objects.join(', ')
    transformed_data
  end

  def generate_problem_create_activity(activity)
    activity_object_changes = activity[:content][:changes]
    transformed_text = I18n.t('problem_activities.problem_create',  id: activity[:object][:id], type_of_action: activity_object_changes.key?(:import_id) ? I18n.t('common_activities.imported') : I18n.t('common_activities.created') )
    unless activity[:actor][:id].eql?(activity_object_changes[:requester_id][1])
      transformed_text << I18n.t('problem_activities.created_on_behalf', link: generate_link({ type: :user, id: activity_object_changes[:requester_id].last, name: ( activity_object_changes[:requester_name].nil? ? '' : activity_object_changes[:requester_name].last )}) )
    end
    transformed_text
  end

  def generate_pblm_update_activity(activity)
    transformed_data = {}
    transformed_objects = []

    activity_object_changes = activity[:content][:changes]
    if activity_object_changes.key?(:workspace_name) && Workspace.multi_workspace_mode?
      content = get_content(activity_object_changes, :workspace_name)
      populate_problem_gen_activity transformed_objects, content, :workspace_name, activity_object_changes
    end
    activity_object_changes.each do |key, _value|
      content = get_content activity_object_changes, key
      case key
      when :item_category, :sub_category, :category, :status_name, :priority_name, :impact_name, :due_by, :planned_start_date, :planned_end_date, :planned_effort
        populate_problem_gen_activity transformed_objects, content, key, activity_object_changes
      when :owner_name, :group_name
        populate_owner_group_activity transformed_objects, activity_object_changes, content, key
      when :department_name
        populate_department_activity transformed_objects, activity_object_changes, content
      when :attached, :detached, :deleted
        populate_deleted_attached_activity transformed_objects, content, key
      when :assets
        populate_assets_activity transformed_objects, content
      when :analysis_section, :solution, :known_error
        populate_analysis_solution_activity transformed_objects, content, key
      when :custom_fields
        populate_custom_fields_activity transformed_data, activity_object_changes, key
      when :subject, :description
        populate_subject_activity transformed_data, activity, key
      when :requester_name
        populate_requester_activity transformed_objects, activity_object_changes, activity, content
      when :watchers
        populate_subscription_activity(transformed_objects, activity_object_changes, key)
      when :attachments
        transformed_objects << populate_attachment_activity(_value.with_indifferent_access)
      when :sla_policy
        transformed_objects << generate_activity_with_link(activity_object_changes, key, :problem_sla_policy, 'problem_activities.sla_policy')
      when :business_calendar
        transformed_objects << generate_activity_with_link(activity_object_changes, key, :business_hour, 'problem_activities.business_calendar')
      when :asset, :device, :resource, :business_service
        next unless Account.current.itam_powered_from_device42?
        populate_itam_association_activity(key, _value, transformed_objects)
      end
    end

    transformed_data[:content] = transformed_objects
    transformed_data
  end

  def populate_problem_gen_activity(transformed_objects, content, key, activity_object_changes)
    if[:due_by, :planned_start_date, :planned_end_date].include?(key)
      formatted_date = account_format_date_in_user_time_zone(activity_object_changes[key].last)
      transformed_objects << I18n.t("problem_activities.#{key}",  content: formatted_date )
    elsif [:item_category, :sub_category, :category, :status_name].include?(key)
      transformed_objects << I18n.t("common_activities.#{key}",  content: custom_label(content) )
    else
      transformed_objects << I18n.t("common_activities.#{key}",  content: content )
    end
  end

  def populate_pblm_deleted_activity(transformed_objects, content)
    if content == true
      transformed_objects << I18n.t('problem_activities.deleted')
    else
      transformed_objects << I18n.t('problem_activities.restored')
    end
  end

  def get_content(activity_object_changes, key)
    activity_object_changes[key].is_a?(Array) ? activity_object_changes[key].last : activity_object_changes[key]
  end

  def populate_analysis_solution_activity(transformed_objects, content, key)
    if(key.eql?(:analysis_section))
      operation, label = content.first
      transformed_objects << I18n.t("problem_activities.analysis.#{operation}", name: I18n.t("problem_activities.#{label}"))
    elsif(key.eql?(:solution))
      operation, label = content.first
      transformed_objects << I18n.t("problem_activities.solution.#{operation}", name: label)
    elsif(key.eql?(:known_error))
      transformed_objects << I18n.t('problem_activities.known_issue', content: content)
    end
  end

  def populate_deleted_attached_activity(transformed_objects, content, key)
    if(key.eql?(:deleted))
      populate_pblm_deleted_activity transformed_objects, content
    else
      populate_attach_detach_activity transformed_objects, content, key, MODULES
    end
  end

  private

  def extract_model_changes(changes, *expected_keys)
    return {} if changes.blank?
    changes.slice(*expected_keys)
  end

  def generate_activity_with_link(changes, key, type, translation)
    return if changes[key].blank?
    link = generate_link({ type: type, id: changes[key][:id], name: changes[key][:name], workspace_id: changes[key][:workspace_id] })
    I18n.t(translation,  link: link )
  end
end
