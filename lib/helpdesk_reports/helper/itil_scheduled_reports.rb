module HelpdeskReports::Helper::ItilScheduledReports

  DESCRIPTION_MAX_LENGTH = 1_000_000
  SUBJECT_MAX_LENGTH = 400

  def delete_scheduled_report(custom_report)
    scheduled_report = custom_report.scheduled_tasks.owned_by(current_user).first
    scheduled_report.destroy if scheduled_report
  end
  
  def save_scheduled_report custom_report
    @schedule_errors = []
    unless custom_report.scheduled_tasks.owned_by(current_user).first
      scheduled_task = build_scheduled_task(custom_report)
    else 
      scheduled_task = retrieve_scheduled_task(custom_report)
    end
    
    if(scheduled_task && scheduled_task.valid?)
      scheduled_task.save
      {
        status: 200, 
        id: custom_report.id,
        custom_report_name: custom_report.name,
        data: scheduled_task.scheduled_export_params,
      }
    else
      {
        status: 422, 
        errors: error_messages(scheduled_task)
      }
    end
  end
  
  private

  def build_scheduled_task custom_report
    task_config = @schedule[:scheduled_task]
    scheduled_task = custom_report.scheduled_tasks.build(
      frequency: task_config[:frequency].to_i,
      minute_of_day: task_config[:minute_of_day].to_i,
      day_of_frequency: task_config[:day_of_frequency].to_i,
      start_date: Time.now.utc,
      status: Helpdesk::ScheduledTask::STATUS_NAME_TO_TOKEN[:available]
    )
    
    build_schedule_configuration scheduled_task
    scheduled_task
  end
  
  def retrieve_scheduled_task custom_report
    task_config = @schedule[:scheduled_task].symbolize_keys
    scheduled_task = custom_report.scheduled_tasks.owned_by(current_user).first
    status = scheduled_task.enqueued? ? scheduled_task.status : 0
    
    scheduled_task.update(
      frequency: task_config[:frequency].to_i,
      minute_of_day: task_config[:minute_of_day].to_i,
      day_of_frequency: task_config[:day_of_frequency].to_i,
      # start_date: Date.today,
      # end_date: Date.today + 100.years,
      status: status
    )
    @schedule_errors |= scheduled_task.errors.to_h.values if scheduled_task.errors
    sch_config = scheduled_task.schedule_configurations.with_notification_type(:email_notification).first
    config_saved = sch_config ? update_schedule_configuration(sch_config) : build_schedule_configuration(scheduled_task)
    @schedule_errors |= sch_config.errors.to_h.values if sch_config.errors
    config_saved ? scheduled_task : false
  end
  
  def build_schedule_configuration scheduled_task
    desc = schedule_email_description
    scheduled_task.schedule_configurations.build(
      notification_type: Helpdesk::ScheduleConfiguration::NOTIFICATION_TYPE_TO_TOKEN[:email_notification],
      description: desc,
      config_data: schedule_config_params
    )
  end
  
  def update_schedule_configuration sch_config
    desc = schedule_email_description
    sch_config.update(
      notification_type: Helpdesk::ScheduleConfiguration::NOTIFICATION_TYPE_TO_TOKEN[:email_notification],
      description: desc,
      config_data: schedule_config_params
    )
  end
  
  def schedule_config_params
    sch_config = @schedule[:schedule_configuration][:config]
    {
      :emails => sch_config[:emails].collect{|email| Mail::Address.new(email).address },
      :subject => sanitize_string(sch_config[:subject], SUBJECT_MAX_LENGTH),
      :export_format => sch_config[:format],
      :custom_report_module => sch_config[:custom_report_module]
    }
  end

  def schedule_email_description
    sanitize_string(@schedule[:schedule_configuration][:config][:description], DESCRIPTION_MAX_LENGTH)
  end
  
  def sanitize_string string , len
    string.length > len ? "#{string[0..len]}..." : string
  end
  
  def error_messages scheduled_task
    err = @schedule_errors
    err |= scheduled_task.errors.to_h.values if scheduled_task
    err.push(I18n.t('custom_reports.scheduled_reports.schedule_dialog.errors.general')) if err.blank?
    err.join('. ')
  end
  
end