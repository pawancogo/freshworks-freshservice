# frozen_string_literal: true

class Export::CustomReports::Workers::BaseMigrationWorker < BaseWorker
  sidekiq_options queue: :custom_report_migration, retry: 0, backtrace: true

  def batch_size(args)
    batch_size = 1000
    batch_size = args[:batch_size] if !args[:batch_size].nil? && args[:batch_size] < 1000
    batch_size
  end

  def migrate_report?(args)
    (!args[:perform_migration].nil?) ? args[:perform_migration] : true
  end

  def perform_edit?(args)
    (!args[:should_perform_update].nil?) ? args[:should_perform_update] : true
  end

  def retry_mode?(args)
    (!args[:should_retry_failed].nil?) ? args[:should_retry_failed] : false
  end

  def new_widget_name?(args)
    (!args[:new_widget_name].nil?) ? args[:new_widget_name] : false
  end

  def migrate_report(payload)
    Export::CustomReports::Helpers::AnalyticsRequestHelper.create_analytic_report(nil, @account.id, payload)
  end

  def enqueue_edit_job(mode, is_public_scope = false, data = {}, schedule_state = false)
    SidekiqWorker.enqueue(Export::CustomReports::Workers::ReportModificationWorker, {
      "account_id": @account.id,
      "mode": mode,
      "batch_size": 25,
      "public_scope": is_public_scope,
      "schedule_state": schedule_state,
      "custom_reports": data[:custom_reports],
      "default_reports": data[:default_reports]
    })
  end
end
