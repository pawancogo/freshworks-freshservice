# frozen_string_literal: true
module Freshrelease::FreshreleaseUtil
  include ::FormatDates

  EVENT_TO_NOTIFICATION_MAPPING = {
    project_assignment: Itil::EmailNotificationConstants::FR_PROJECT_ASSIGNED,
    project_reassignment: Itil::EmailNotificationConstants::FR_PROJECT_REASSIGNED,
    project_reschedule: Itil::EmailNotificationConstants::FR_PROJECT_RESCHEDULED,
    project_start_date_reminder: Itil::EmailNotificationConstants::FR_PROJECT_START_DATE_REMINDER,
    project_end_date_reminder: Itil::EmailNotificationConstants::FR_PROJECT_END_DATE_REMINDER,
    project_completed: Itil::EmailNotificationConstants::FR_PROJECT_COMPLETED,
    project_archived: Itil::EmailNotificationConstants::FR_PROJECT_ARCHIVED,
    project_member_addition: Itil::EmailNotificationConstants::FR_PROJECT_MEMBER_ADDED,
    project_member_deletion: Itil::EmailNotificationConstants::FR_PROJECT_MEMBER_REMOVED,
    issue_assignment: Itil::EmailNotificationConstants::FR_PROJECT_TASK_ASSIGNED,
    issue_reassignment: Itil::EmailNotificationConstants::FR_PROJECT_TASK_REASSIGNED,
    issue_reschedule: Itil::EmailNotificationConstants::FR_PROJECT_TASK_RESCHEDULED,
    comment: Itil::EmailNotificationConstants::FR_PROJECT_TASK_COMMENT_ADDED,
    comment_mention: Itil::EmailNotificationConstants::FR_PROJECT_TASK_MENTIONED,
    watcher_assignment: Itil::EmailNotificationConstants::FR_PROJECT_TASK_WATCHER_ADDED,
    watcher_unassignment: Itil::EmailNotificationConstants::FR_PROJECT_TASK_WATCHER_REMOVED,
    issue_start_date_reminder: Itil::EmailNotificationConstants::FR_PROJECT_TASK_START_DATE_REMINDER,
    issue_end_date_reminder: Itil::EmailNotificationConstants::FR_PROJECT_TASK_END_DATE_REMINDER
  }

  def preformatted_notification?(fr_notification_type)
    Itil::EmailNotificationConstants::FR_PROJECT_PREFORMATTED_NOTIFICATIONS_LIST.include?(fr_notification_type)
  end

  # perform any processing required before rendering notification
  # can be build upon in future by giving other options
  def preprocess_payload(payload, options)
    timestamp_regex = Regexp.new('^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2} UTC$')
    payload.each do |_key, value|
      preprocess_payload(value, options) if value.is_a?(Hash)

      begin
        # transform date time values
        if value.is_a?(String) && value.match(timestamp_regex).present?
          # covert timestamp to user time zone as freshrelease will send date time value in UTC like '2020-09-26 08:53:17 UTC'
          parsed_timestamp = options[:time_zone].present? ? Time.parse(value).in_time_zone(options[:time_zone]) : Time.zone.parse(value)

          # convert timestamp to account format
          value.replace(date_in_account_format(parsed_timestamp))
        end
      rescue => exception
        Rails.logger.error(":::: ERROR in payload preprocessing - Detials: #{exception.message}")
      end
    end
  end

  def fr_entity_base_url
    return unless Account.current.fr_app.present?
    Account.current.fr_pm_enabled? ? Ember::Constants::PM_ENTITY_BASE_URL : "https://#{Account.current.fr_app[:configs][:inputs][:domain]}/ws/"
  end

  def freshrelease_activity(fr_item_details)
    fr_project_key, _fr_issue_id = fr_item_details[:key].split('-')
    url = fr_entity_base_url + fr_project_key
    url = url + '/tasks/' + fr_item_details[:key] if fr_item_details[:fr_item_type].eql?('issue')

    @model_changes ||= {}
    @model_changes[:freshrelease_properties] = {
      key: fr_item_details[:key],
      name: fr_item_details[:name],
      action: fr_item_details[:action],
      fr_item_type: fr_item_details[:fr_item_type],
      url: url
    }

    collect_model_changes
    push_to_central_v2
  end

  def log_activity(itil_item_type, itil_item_id, fr_item_type, action)
    # Log only activities for tickets changes and assets.
    return unless ['Helpdesk::Ticket', 'Itil::Change', 'Cmdb::ConfigItem'].include?(itil_item_type)

    # Skip activity logging if the task / project was created through workflows as the workflow would have already logged this information.
    # This case can is true when @response_data is nil as workflow does not use the controller method.
    return if @response_data.blank?

    itil_item = case itil_item_type
                when 'Helpdesk::Ticket'
                  Account.current.tickets.find_by(display_id: itil_item_id)&.itil_ticket
                when 'Itil::Change'
                  Account.current.itil_changes.find_by(display_id: itil_item_id)
                when 'Cmdb::ConfigItem'
                  Account.current.config_items.find_by(display_id: itil_item_id)
                end

    # The following block is to handle creation of issue and project where keys can only be obtained from the success response.
    if @activity_data.blank?
      @activity_data = {}
      @activity_data[:key] = @response_data.dig(:body, fr_item_type, 'key')
      @activity_data[:name] = @response_data.dig(:body, fr_item_type, 'name')
    end

    return unless itil_item.present? && @activity_data[:key].present? && @activity_data[:name].present?
    fr_item_details = {
      key: @activity_data[:key],
      name: @activity_data[:name],
      action: action,
      base_url: "https://#{@domain}/",
      fr_item_type: fr_item_type
    }
    itil_item.freshrelease_activity(fr_item_details)
  end

  def merge_tasks(fs_tasks, fr_tasks, ascending)
    sorted_array = []
    while !fs_tasks.empty? && !fr_tasks.empty?
      less_than = fs_tasks.first[:due_date] < fr_tasks.first[:due_date]
      if (less_than && ascending) || (!less_than && !ascending)
        sorted_array.push(fs_tasks.shift)
      else
        sorted_array.push(fr_tasks.shift)
      end
    end
    return sorted_array.concat(fs_tasks).concat(fr_tasks)
  end

  # transform_fr_task and transform_fs_task converts tasks from freshrelease and freshservice into a common format
  # rubocop:disable Metrics/AbcSize
  def transform_fs_task(task)
    fs_task = {
      id: task.id,
      taskable_type: task.taskable_type,
      taskable_id: task.taskable_id,
      taskable_display_id: task.taskable_display_id,
      display_id: task.display_id,
      status: task.status,
      title: task.title,
      created_at: task.created_at,
      start_date: task.start_date,
      due_date: task.due_date,
      completed: task.completed?,
      due_status: due_status(task),
      group: task.group,
      group_name: task.group && task.group.name,
      owner: task.owner_id,
      owner_name: task.owner && task.owner.name_with_suffix,
      taskable_name: task.taskable_type.eql?('Project') ? "\#PRJ-#{task.taskable_display_id}" : task.taskable.human_display_id,
      taskable_url: taskable_url(task.taskable_display_id, task.taskable_type),
      task_object: task
    }
    fs_task[:workspace_id] = task.workspace_id if Workspace.multi_workspace_mode? && !task.taskable_type.eql?('Project')
    fs_task
  end

  def transform_fr_task(task, fr_base_url)
    return {
      id: task['id'],
      taskable_type: 'Freshrelease',
      taskable_id: task['key'].split('-')[0],
      display_id: task['key'],
      taskable_display_id: task['key'].split('-')[0],
      status: task['status_category'],
      title: task['title'],
      created_at: task['created_at'],
      due_date: task['due_by'],
      completed: task['resolved'],
      start_date: task['start_date'],
      due_status: fr_task_due_status(task),
      group: nil,
      group_name: nil,
      owner: task['owner_id'],
      owner_name: task['owner_name'],
      taskable_name: task['key'].split('-')[0],
      taskable_url: taskable_url(task['key'].split('-')[0], 'Freshrelease', {fr_base_url: fr_base_url}),
      task_object: task
    }
  end
  # rubocop:enable Metrics/AbcSize
end
