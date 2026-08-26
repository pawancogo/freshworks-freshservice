class HelpdeskReports::ScheduledReports::ItilWorker

  attr_reader :task
  
  def initialize task
    @task = task
  end

  def perform
    params = build_params
    trigger_export(params)
  end

private

  def trigger_export(params)
    raise StandardError.new("Schedule report - Export format unspecified!") unless Itil::CustomReports::Constants::ReportConstants::EXPORTER.key?(params[:export_format])
    # current_account & current_user are set in Reports::ItilScheduledReports
    c_report = Account.current.custom_reports.find(params[:id])
    c_report.export(params)
  end

  def build_params
    schedule_config = task.schedule_configurations.with_notification_type(:email_notification).first
    if schedule_config.present?
      config_data = schedule_config.config_data 
      {
        account_id: task.account_id,
        id: task.schedulable_id,
        export_format: config_data[:export_format],
        export_type: "itil_custom_reports",
        current_user_id: task.user_id,
        to_emails: config_data[:emails],
        subject: config_data[:subject],
        scheduled_report: true,
        message: schedule_config.description,
        frequency: I18n.t("custom_reports.scheduled_reports.schedule_dialog.labels.#{task.frequency_name}")
      }
    else
      raise StandardError.new("Schedule report - ScheduleConfig not present for task - #{task.id} Account - #{task.account_id}!")
    end
  end
  
end
