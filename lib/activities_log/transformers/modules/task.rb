# frozen_string_literal: true

module ActivitiesLog::Transformers::Modules::Task
  include DateTimeFormatter
  def task_transformer(activity)
    task_property_transformer_data = []
    task_unique_properties = activity[:content]
    task_object_changes = task_unique_properties[:changes]
    dependency_type = activity.dig(:object, :tasks_dependency_type)
    finish_to_start_dependency = dependency_type.present? && dependency_type.to_i.eql?(Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
    return if task_unique_properties[:is_dependent_task]
    task_transformer_data = {}
    sub_contents = []
    parent_mod = activity.dig(:object).dig(:type)
    parent_mod_sequencing_flag = %w(problem change).include?(parent_mod)
    task_sequencing_attributes = Set.new if parent_mod_sequencing_flag

    case activity[:action].to_sym
    when :task_delete, :task_destroy
      #handling this for migration use case where older tasks donot have task_display_id stored in activties table
      human_display_id = task_unique_properties[:child_human_display_id] ? "(##{task_unique_properties[:child_human_display_id]})" : ""
      return I18n.t("activities_log.task_delete",  :content => "#{task_unique_properties[:child_title]} #{human_display_id}" )
    when :task_create, :task_update
      if activity.dig(:content, :changes, :deleted, 1)
        human_display_id = task_unique_properties[:child_human_display_id] ? "(##{task_unique_properties[:child_human_display_id]})" : ""
        if parent_mod_sequencing_flag
          task_sequencing_attributes << 'stack_rank'
          task_sequencing_attributes << 'status'.pluralize if finish_to_start_dependency
        end
        task_content = I18n.t("activities_log.task_delete",  content: "#{task_unique_properties[:child_title]} #{human_display_id}" )
      end
      task_object_changes.each do |task_property, value|
        case task_property.to_sym
        when :notify_before
          task_property_transformer_data << I18n.t("activities_log.task.notify_before",  :notify_before => Itil::ItTask::NOTIFY_NAMES_BY_KEY[task_object_changes[:notify_before].last] )
        when :due_date, :planned_start_date, :planned_end_date
          task_property_transformer_data << I18n.t("activities_log.task.#{task_property}", task_property.to_sym => account_format_date_in_user_time_zone(task_object_changes[task_property.to_sym].last, include_year: true))
        when :status_name
          next if parent_mod.blank?
          status_text = Task::Status.fetch_status_name_by_key(parent_mod, task_object_changes[:status].last)
          task_property_transformer_data << I18n.t("activities_log.task.status",  status: status_text )
          task_sequencing_attributes << 'status'.pluralize if parent_mod_sequencing_flag && finish_to_start_dependency
        when :group_name
          task_property_transformer_data << I18n.t("activities_log.task.group_name",  group: task_object_changes[:group_id].last.nil? ? I18n.t('none').downcase : generate_link({ type: :group, name: task_object_changes[:group_name].last, id: task_object_changes[:group_id].last, workspace_id: task_object_changes[:workspace_id]&.last}) )
        when :owner_name
          task_property_transformer_data << I18n.t("activities_log.task.owner_name",  :agent => task_object_changes[:owner_id].last.nil? ? I18n.t('none').downcase : generate_link({ type: :user, id: task_object_changes[:owner_id].last, name: task_object_changes[:owner_name].last }) )        
        when :description
          task_property_transformer_data << I18n.t("activities_log.task.description") if activity[:action].eql?('task_update')
        when :title
          task_property_transformer_data.unshift(I18n.t("activities_log.task.title",  :title => task_object_changes[:title].last ))
        when :planned_effort
          task_property_transformer_data << I18n.t("activities_log.task.planned_effort",  planned_effort: (task_object_changes[:planned_effort].last || I18n.t('none').downcase ))
        when :custom_fields
          next if task_object_changes[:custom_fields].empty?
          sub_contents.insert(0, transform_task_custom_fields(task_object_changes[:custom_fields]))
        when :ola_policy
          sub_contents << transform_ola_policy(task_object_changes[:ola_policy])
        when :workspace_name
          task_property_transformer_data << I18n.t("common_activities.workspace_name",  content: value.last ) if Workspace.multi_workspace_mode?
        when :stack_rank
            if parent_mod_sequencing_flag
              task_sequencing_attributes << 'stack_rank'
              task_sequencing_attributes << 'status'.pluralize if finish_to_start_dependency
              task_property_transformer_data << I18n.t('activities_log.task.stack_rank_value', stack_rank: value.last)
            end
        end
      end

      task_content = I18n.t("activities_log.#{activity[:action]}",
        content: task_property_transformer_data.empty? ? "" : I18n.t("activities_log.task_content",  content: task_property_transformer_data.join(', ') ), 
        task: generate_link({ 
          type: activity[:object][:type].eql?('problem') ? :problem_task : :change_task,
          id:  activity[:object][:id], 
          task_display_id: task_unique_properties[:child_human_display_id], 
          name: task_unique_properties[:child_title]
        })
      ) unless activity[:action].to_sym.eql?(:task_update) && activity.dig(:content, :changes, :deleted, 1)

      if parent_mod_sequencing_flag && task_unique_properties[:has_dependent_tasks]
        task_sequencing_attributes = task_sequencing_attributes.to_a
        task_sequencing_attributes.map! { |attribute| I18n.t("activities_log.task.#{attribute}") }
        sub_contents << I18n.t('activities_log.task.dependent_tasks_activities', task_attributes: task_sequencing_attributes.join(' and ')) if task_sequencing_attributes.present?
      end

      task_transformer_data[:content] = task_content
      task_transformer_data[:sub_content] = sub_contents.flatten if sub_contents.any?
      task_transformer_data
    end
  end

  def system_task_transformer(activity, task, action)
    task_transformer = []
    last_actions = []
    sub_contents = []
    subflow_content = []
    system_task_transformer_data = []
    subflow_data_mismatch = nil
    transformed_objects = nil
    custom_field_content = nil
    parent_mod = activity.dig(:object).dig(:type)
    parent_mod_sequencing_flag = %w(problem change).include?(parent_mod)

    task.each do |task_property, value|
      if subflow_or_loop_content?(task_property)
        subflow_content.push(value)
        next
      end
      case task_property.to_sym
      when :group
        task_transformer << I18n.t("activities_log.task.group_name",  :group => task[:group][:id].nil? ? I18n.t('none').downcase : generate_link({ type: :group, name: task[:group][:name], id: task[:group][:id] }) )
      when :assigned_to, :assigned_to_agent
        failure_message = task[task_property][:failure_message]
        task_transformer << I18n.t("activities_log.task.owner_name",  agent: agent_link(task, task_property)) + failure_message.to_s
      when :notify_before
        task_transformer << I18n.t("activities_log.task.notify_before",  :notify_before => Itil::ItTask::NOTIFY_NAMES_BY_KEY[task[:notify_before]] )
      when :title
        task_transformer.unshift(I18n.t("activities_log.task.title",  :title => task[:title] ))
      when :subflow_data_mismatch
        subflow_data_mismatch = I18n.t('common_activities.system.subflow_data_mismatch', expected: value[:args][:expected], type: value[:args][:type], key: value[:args][:key], result: value[:args][:result])
      when :loop_invalid_collection
        transformed_objects = I18n.t('common_activities.system.loop_invalid_collection', node: value[:args])
      when :due_date
        task_transformer << I18n.t("activities_log.task.due_date",  :due_date => account_format_date_in_user_time_zone(task[:due_date]) )
      when :planned_start_date, :planned_end_date
        formatted_date = account_format_date_in_user_time_zone(value, { include_year: true })
        task_transformer << I18n.t("activities_log.task.#{task_property}",  task_property.to_sym => bold_tag(formatted_date) )
      when :planned_effort
        task_transformer << I18n.t("activities_log.task.planned_effort",  planned_effort: bold_tag(value) )
      when :status
        # in case of update, task[:status] is as Hash like {"id"=>"3", "name"=>"completed"}
        status_text = if task[:status].is_a?(Hash)
                        next if parent_mod.blank?
                        Task::Status.fetch_status_name_by_key(parent_mod, task[:status][:id].to_i)
                      else
                        Task::Status.translate_status_name(parent_mod, task[:status])
        end
        task_transformer << I18n.t("activities_log.task.status",  status: status_text )
      when :send_email_to_agent
        collection = task[:send_email_to_agent].map do |property|
          generate_link({ type: :user, id: property[:id], name: property[:name] })
        end
        last_actions << I18n.t('common_activities.system_changes.send_email_to_agent',  collection: collection.join(', ') )
      when :send_email_to_group
        collection = task[:send_email_to_group].map do |property|
          generate_link({ type: :group, id: property[:id], name: property[:name] })
        end
        last_actions << I18n.t("common_activities.system_changes.send_email_to_group",  collection: collection.join(', ') )
      when :trigger_webhook
        last_actions << I18n.t('common_activities.system_changes.trigger_webhook')
      when :timer
        status = value[:status] ? 'success' : 'failure'
        activity_key = "ticket_activities.system.timer_#{status}"
        node_name = formated_date(value[:node_name].in_time_zone(User.current.time_zone), {include_year: true})
        last_actions << I18n.t(activity_key, node_name: node_name, reason: value[:reason])
      when :custom_fields
        next if task[:custom_fields].empty?
        sub_contents.insert(0, transform_task_custom_fields(task[:custom_fields]))
      when :ola_policy
        sub_contents << transform_ola_policy(task[:ola_policy], true)
      when :is_dependent_task
        sub_contents << I18n.t('activities_log.task.dependent_tasks_activities', task_attributes: I18n.t('activities_log.task.statuses') ) if parent_mod_sequencing_flag && task[:is_dependent_task].eql?(false) && task[:has_dependent_tasks].eql?(true)
      when :stack_rank
        task_transformer << I18n.t('activities_log.task.stack_rank_value', stack_rank: value) if parent_mod_sequencing_flag
      end
    end
    task_transformer.concat(last_actions)
    system_task_transformer_data << system_task_combine_properties(activity, task, action, task_transformer.to_sentence) if task_transformer.any?
    subflow_content.each do |content|
      system_task_transformer_data << content
    end
    system_task_transformer_data << sub_contents.flatten if sub_contents.any?
    system_task_transformer_data << subflow_data_mismatch if subflow_data_mismatch
    transformed_objects && system_task_transformer_data << transformed_objects
    system_task_transformer_data
  end

  def agent_link(task, key)
    return I18n.t('none').downcase if task[key][:id].to_i == 0
    generate_link({ type: :user, id: task[key][:id], name: task[key][:name] })
  end

  def system_task_combine_properties(activity, task, action, task_transformer)
    task_action = action
    action = :update_task.eql?(action.to_sym) ? 'activities_log.task_update' : 'activities_log.task_create'
    if task_action.eql?(:add_task) && task[:success].eql?(false) && task[:failure_message]
      I18n.t('activities_log.task_addition_failure', title: task[:title], failure_message: task[:failure_message])
    else
      title = task[:properties] ? task[:properties][:title] : task[:title]
      display_id = task[:properties] ? task[:properties][:display_id] : task[:display_id]
      I18n.t(action, content: I18n.t('activities_log.task_content', content: task_transformer),
             task: generate_link({type: :change_task, id: activity[:object][:id], name: title, task_display_id: display_id}))
    end
  end

  def transform_task_custom_fields(task_custom_fields)
    task_custom_field_content = []
    modifed_field_names = []
    task_custom_fields.each do |field_label, field_value|
      field_label = CustomTranslate.label(field_label.to_s)
      value = field_value.last.to_s
      if value.eql?(Enrichment::Constant::MODIFIED_FIELD)
        modifed_field_names << bold_tag(field_label)
      else
        value = is_valid_date?(value) ? account_format_date_in_user_time_zone(value, { include_year: true }) : CustomTranslate.label(value)
        task_custom_field_content << I18n.t("ticket_activities.custom_field_name", field_name: field_label, content:  value)
      end
    end
    task_custom_field_content << I18n.t('ticket_activities.modified_custom_fields_titlize', content: modifed_field_names.to_sentence) if modifed_field_names.present?
    task_custom_field_content.to_sentence
  end

  def transform_ola_policy(activity, system_changes = false)
    sub_contents = []
    sub_contents << I18n.t('ticket_activities.ola_execution', ola_policy_link: generate_link({ type: :ola_policy, id: activity[:id], name: activity[:name], workspace_id: activity[:ola_workspace_id]}))
    sub_contents << I18n.t('ticket_activities.bh_execution', bh_link: generate_link({ type: :business_hour, id: activity[:bh_id], name: activity[:bh_name], workspace_id: activity[:bh_workspace_id]})) if activity.key?(:bh_id)
    sub_contents.map! { |content| "#{I18n.t('audit_log.transformer.system')} " + content } unless system_changes
    sub_contents
  end
end
