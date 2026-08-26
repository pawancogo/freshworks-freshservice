# frozen_string_literal: true

class Export::CustomReports::Workers::CustomReportsMigrationWorker < Export::CustomReports::Workers::BaseMigrationWorker
  # rubocop:disable MCop/CopDisableFinder, Metrics/AbcSize
  def pre_process_data(args)
    @account = Account.current
    return false if account.nil? || (NewFeature.greater_than?(:freshvisuals, account.id))
    @application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    @data_process_manager = Export::CustomReports::ReportStorageDataProcessor::ReportsMigrationS3DataProcessor.new(Export::CustomReports::Constants::Common::REPORT_MIGRATION_WORKER_MODES[:custom_reports_migration_worker], args[:s3_storage_only])
    @perform_migration = migrate_report?(args)
    @perform_edit = perform_edit?(args)
    @retry_mode = retry_mode?(args)
    @batch_length = batch_size(args)
    @new_widget_name = new_widget_name?(args)
    @reports_data = args[:custom_reports]
    @fallback_accounts = args[:fallback_accounts] || []
    true
  end

  def perform(args)
    return unless pre_process_data(args)
    if reports_data.present?
      process_supplied_reports_migration
    elsif retry_mode
      retry_migration_failed_reports
    else
      process_all_reports
    end
    data_process_manager.dump_data_to_s3 if perform_migration
    Rails.logger.info("migration execution done for account #{@account.id} and data pushed to s3")
    if @perform_edit && perform_migration
      data = {}
      data[:custom_reports] = reports_data
      enqueue_edit_job(:ALL_OPERATION_ON_CR_ONLY, args[:public_scope], data, args[:schedule_state])
    end
  ensure
    Export::CustomReports::Helpers::AuthHelper.clear_thread_instance
    Account.reset_current
  end

  private

  attr_accessor :data_process_manager, :application_id, :account, :perform_migration, :retry_mode, :batch_length, :reports_data

  def process_all_reports
    account.custom_reports.find_in_batches(batch_size: batch_length) do |c_reports|
      c_reports.each do |c_report|
        migrate_and_compute_status(c_report, perform_migration)
      end
    end
  end

  def process_supplied_reports_migration
    reports_data.each_slice(batch_length) do |reports|
      reports.each do |report_id|
        begin
          migrate_and_compute_status(account.custom_reports.find(report_id), perform_migration)
        rescue
          Rails.logger.error("cannot find report with id: #{report_id} hence skipping ......")
        end
      end
    end
  end

  def retry_migration_failed_reports
    migration_failed_data = Export::CustomReports::Helpers::S3ApiHelper.fetch_data(Export::CustomReports::Helpers::S3ApiHelper.s3_cr_migration_failure_path)
    Rails.logger.info("reports meta not present in migration failure datas: #{migration_failed_data}") and return if migration_failed_data[:reports_meta].blank?
    migration_failed_data[:reports_meta].each_slice(batch_length) do |failed_reports|
      failed_reports.each do |report|
        begin
          migrate_and_compute_status(account.custom_reports.find(report[:itil_custom_reports_id]), perform_migration)
        rescue
          Rails.logger.error("cannot find report with id: #{report[:itil_custom_reports_id]} hence skipping ......")
        end
      end
    end
  end

  def migrate_and_compute_status(c_report, perform_migration)
    begin
      if contract_report?(c_report)
        Rails.logger.info("contract report is supplied, hence skipping: #{c_report.id}")
        return
      end
      payload = generate_payload(c_report)
      Rails.logger.info("Migraqtion Payload: #{payload}")
      return unless perform_migration
      response = migrate_report(payload)
      Rails.logger.info("Response: #{response}")
      migrated_report = nil
      scheduled_task = nil
      if c_report.scheduled_tasks.present? && response['newReportIds'].present?
        migrated_report = analytic_report(response['newReportIds'][0])
        scheduled_task = Export::CustomReports::Helpers::CommonHelperMethods.schedule_for_migration(c_report)
      end
      data_process_manager.split_success_and_failure(c_report.id, response, migrated_report, scheduled_task)
    rescue => e
      Rails.logger.info "#{Account.current.id} - #Error occurred for custom_report '#{c_report.id}':\n#{e.message}"
      response = {}
      response['totalReportsFailed'] = 1
      response['failedReportsMeta'] = []
      response['failedReportsMeta'] << {
        "ErrorCode": 400,
        "error": e.message,
        "trace": e.backtrace
      }
      data_process_manager.split_success_and_failure(c_report.id, response)
    end
  end

  def generate_payload(c_report)
    tenant_id = account.id
    payload = {
      applicationId: application_id,
      tenantId: tenant_id
    }
    payload.merge!(Export::CustomReports::RequestObjects::Report.render_as_hash([c_report], view: :create, root: 'reportsMeta', application_id: @application_id, tenant_id: tenant_id, new_widget_name: @new_widget_name, transformation_helper: Export::CustomReports::Helpers::TransformationHelper.new(c_report), fallback_account_ids: @fallback_accounts))
    payload
  end

  def analytic_report(existing_id)
    Export::CustomReports::Helpers::AnalyticsRequestHelper.fetch_analytics_report_meta(nil, existing_id)
  end

  def contract_report?(report)
    report.module_name.eql?('contract')
  end
  # rubocop:enable MCop/CopDisableFinder, Metrics/AbcSize
end
