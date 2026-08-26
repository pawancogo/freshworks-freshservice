# frozen_string_literal: true

class Export::DefaultReports::Workers::DefaultReportsViewMigrationWorker < Export::CustomReports::Workers::BaseMigrationWorker
  def perform(args)
    @account = args[:acc] || Account.current
    return if @account.nil? || NewFeature.greater_than?(:freshvisuals, @account.id)
    @account.make_current
    @application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    @data_process_manager = Export::CustomReports::ReportStorageDataProcessor::ReportsMigrationS3DataProcessor.new(Export::CustomReports::Constants::Common::REPORT_MIGRATION_WORKER_MODES[:default_reports_migration_worker], args[:s3_storage_only])
    @perform_migration = migrate_report?(args)
    @perform_edit = perform_edit?(args)
    in_retry_mode = retry_mode?(args)
    @reports_data = args[:default_reports]
    @s3_helper ||= Export::CustomReports::Helpers::S3ApiHelper
    @file_name = Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME
    @success_data_array = []
    @failure_data_array = []

    # batch_size = args[:batch_size] || 1
    Rails.logger.info("Default Reports View Migration Worker invoked for account id: #{@account.id}")
    user = User.find_by(account_id: @account.id, user_role: User::USER_TYPE_CODE[:system_user])
    tkt_attribute_obj = Export::CustomReports::AttributeMapper::TicketAttributeMapper.new(@account.id)
    # Rails.logger.info(tkt_attribute_obj)
    return if user.nil? || tkt_attribute_obj.nil?

    if in_retry_mode
      # read from s3 failed dir
      # return unless @s3_helper.file_present?(@s3_helper.s3_dr_migration_failure_path, @file_name)
      report_data = @s3_helper.fetch_data(@s3_helper.s3_dr_migration_failure_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, args[:s3_storage_only])
      if report_data&.dig(:reports_meta).present?
        report_data[:reports_meta].each do |view|
          begin
            migrate_and_compute_status(@account.report_filters.find(view[:itil_custom_reports_id]), tkt_attribute_obj, user, @perform_migration)
          rescue => e
            Rails.logger.error("Error occurred during the retry of default report view failures : #{@account.id} - #{view[:itil_custom_reports_id]} #{e.inspect}")
          end
        end
      else
        Rails.logger.info("Empty data in failure folders, hence exiting view migration for : #{@account.id}")
      end
      # # the reports which are success
      # ids_to_to_deleted = @success_data_array.map { |report| report[:report_filters_id] }
      # @s3_helper.delete_report_migration_status(ids_to_to_deleted, get_s3_failure_dir_path, @file_name)
    else
      if @reports_data.present?
        # migration of perticular view
        @reports_data.each do |report|
          view = @account.report_filters.find_by(id: report)
          migrate_and_compute_status(view, tkt_attribute_obj, user, @perform_migration) unless view.nil?
        end
      else
        @account.report_filters.each do |view|
          migrate_and_compute_status(view, tkt_attribute_obj, user, @perform_migration)
        end
      end
    end
    migrate_default_reports(user, tkt_attribute_obj)
    @data_process_manager.dump_data_to_s3 if @perform_migration
    if @perform_edit && @perform_migration
      data = {}
      data[:default_reports] = @reports_data
      data[:custom_reports] = []
      enqueue_edit_job(:ALL_OPERATION_ON_DR_ONLY, args[:public_scope], data, args[:schedule_state])
    end
  rescue => e
    Rails.logger.error("Some error occurred during migration with reason #{e.message}\n#{e.backtrace}")
  ensure
    Export::CustomReports::Helpers::AuthHelper.clear_thread_instance
    Account.reset_current
  end

  private

  def migrate_and_compute_status(view, tkt_attribute_obj, user, perform_migration)
    response = {}
    begin
      Rails.logger.info("Account id: #{@account.id} View id: #{view.id} Type: #{view.report_type}")
      payload = generate_payload(view, user, tkt_attribute_obj)
      Rails.logger.info("Payload: #{payload}")
      return unless perform_migration
      Rails.logger.info('Invoking analytics POST api')
      response = migrate_report(payload)
      Rails.logger.info("POST api Response: #{response}")
    rescue => e
      response = dummy_error_payload(e) if response.blank?
    ensure
      @data_process_manager.split_success_and_failure(view.id, response)
    end
  end

  def generate_payload(d_report, user, tkt_attribute_obj)
    # initialise global vars to use across the multple reports
    report_meta_params = Export::DefaultReports::Constants::Common::REPORT_PARAMS_BY_TYPE[d_report.report_type]
    reports_raw_meta = Export::CustomReports::RequestObjects::Report.render_as_hash([report_meta_params], view: :default_view, root: :reportsMeta, tkt_attribute_obj: tkt_attribute_obj, user: user)
    # reports_raw_meta_copy = Marshal.load(Marshal.dump(reports_raw_meta))
    request_json = Export::DefaultReports::Helper::ReportConstructor.new.build_report(d_report, reports_raw_meta, tkt_attribute_obj)
    request_json['applicationId'] = @application_id
    request_json['tenantId'] = @account.id
    request_json
  end

  # Below methods are only for default report(not view) migration.
  def migrate_default_reports(user, ticket_attribute_helper)
    templates = Export::DefaultReports::Constants::Common::REPORT_TEMPLATES_BY_TYPE
    fake_report_id = 0
    templates.each do |report_class, report_types|
      report_obj = report_class.to_s.constantize
      report_types.each do |report_type|
        fake_report_id += 1
        payload = report_obj.payload(user, ticket_attribute_helper, report_type)
        request_analytics_to_create_report("DR-#{fake_report_id}", { "reportsMeta": [payload], "applicationId": @application_id, "tenantId": Account.current.id })
      end
    end
  end

  def request_analytics_to_create_report(view_id, payload)
    response = {}
    begin
      Rails.logger.info("#{view_id} - Payload: #{payload}")
      return unless @perform_migration
      response = migrate_report(payload)
      Rails.logger.info("POST api Response: #{response}")
    rescue => e
      Rails.logger.info("error occurred while generating the response #{e.inspect} \n#{e.backtrace}")
      response = dummy_error_payload(e) if response.blank?
    ensure
      @data_process_manager.split_success_and_failure(view_id, response)
    end
    response
  end

  def dummy_error_payload(error)
    response = {}
    response['totalReportsFailed'] = 1
    response['failedReportsMeta'] = []
    response['failedReportsMeta'] << {
      "ErrorCode": 400,
      "error": error.message,
      "trace": error.backtrace
    }
    response
  end
end
