# frozen_string_literal: true
module Export::CustomReports::Helpers::ReportUpdateHelper
  class ReportUpdator
    # rubocop:disable Metrics/AbcSize, MCop/CopDisableFinder
    def initialize(init_params)
      @batch_size = init_params[:batch_size] || 25
      @should_make_report_public = init_params[:public_scope]
      @schedule_state = init_params[:schedule_state]
      @file_read_path = init_params[:file_path]
      @s3_manager = Export::CustomReports::ReportStorageDataProcessor::ReportsUpdateS3Manager.new(init_params[:s3_storage_only])
      update_reports_data(init_params[:reports_data])
      @application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
      @account = Account.current
    end

    def update_reports_data(reports_data)
      Rails.logger.error('supplied data is wrong, one of the required fields is empty') and return if invalid_data?(reports_data)
      @data = s3_manager.fetch_data(nil, @file_read_path, reports_data)
    end

    # parameters_array
    # 0 - debug mode , boolean value whether to edit analytic reports
    # 1 - update mode, mode based on which the data has to be picked.
    # 2 - boolean whether to edit report or not
    # 3 - disable report schedules
    # 4 - disable reports
    def process_report_updation(*params)
      debug_mode = params[0]
      data_mode = params[1]
      perform_edit = params[2]
      disable_custom_report_schedule = params[3]
      if perform_edit || debug_mode
        result = update_reports(debug_mode, data_mode)
        final_data = process_edit_result(result)
      end
      return unless account_migration_success?
      Rails.logger.info("Account Migration is complete for #{Account.current.id}")
      disable_report_schedules if disable_custom_report_schedule
    end

    private

    attr_accessor :s3_manager, :account, :data

    def update_reports(should_edit = true, update_mode = :ALL_MIGRATION_SUCCESS_DATA)
      data = @data || s3_manager.fetch_data(update_mode, @file_read_path)
      response_array = {}
      %i[custom_reports default_reports].each do |key|
        all_reports = data[key]
        if all_reports.present?
          response_array[key] = []
          all_reports[:reports_meta].each_slice(@batch_size) do |reports|
            reports_meta = []
            reports.each do |report|
              begin
                c_report = report[:itil_custom_reports_id].to_s.include?('DR-') ? default_report_with_edit_params(report) : report(key, report[:itil_custom_reports_id])
                reports_meta << generate_edit_payload_report_meta(c_report, report)
              rescue => e
                Rails.logger.error("#{@account.id} - AN error occurred while generating edit payload: #{report} #{e.inspect}")
                response_array[key] << generate_dummy_error_payload(report[:existingId], e)
              end
            end
            next if reports_meta.blank?
            payload = generate_analytics_edit_report_payload(reports_meta)
            Rails.logger.info("Payload: #{payload}")
            post_payload_data_processing(payload, response_array[key], should_edit)
          end
        end
      end
      response_array
    end

    def report(key, report_id)
      ((key == :custom_reports) ? (@account.custom_reports.find(report_id)) : (@account.report_filters.find(report_id)))
    end

    def post_payload_data_processing(payload, array, should_edit)
      return unless should_edit
      response = edit_analytic_report(payload)
      Rails.logger.info("edit api response #{response}")
      array << response.deep_symbolize_keys!
    end

    def generate_edit_payload_report_meta(report, report_options)
      return report_options[:edit_params] if report_options[:edit_params]
      Export::CustomReports::RequestObjects::Report.render_as_hash(report, view: :edit, report_id: report_options[:existingId], isPublic: @should_make_report_public, should_activate_schedule: @schedule_state, widgets: report_options[:widgets])
    end

    def process_edit_result(result)
      data = s3_manager.split_success_and_failure(result)
      s3_manager.push_data_to_s3(data)
      data
    end

    def edit_analytic_report(payload)
      request_helper = Export::CustomReports::Helpers::AnalyticsRequestHelper
      request_helper.edit_analytics_report(@auth_token, payload, @account.id)
    end

    def generate_analytics_edit_report_payload(reports_meta)
      tenant_id = @account.id
      payload = {
        applicationId: 1,
        tenantId: tenant_id
      }
      payload.merge!({reportsMeta: reports_meta})
      payload
    end

    def disable_report_schedules
      @account.custom_reports.each do |report|
        if report.scheduled_tasks.present?
          task = Export::CustomReports::Helpers::CommonHelperMethods.schedule_for_migration(report)
          task.mark_disabled.save!
        end
      end
    end

    def invalid_data?(data)
      (data[:custom_reports].blank? && data[:default_reports].blank?)
    end

    def account_migration_success?
      data = s3_manager.fetch_data(:ALL_UPDATION_FAILED_DATA, nil, nil, true)
      %i[custom_reports default_reports].each do |key|
        return false unless  data[key] && !data[key][:reports_meta].nil? && data[key][:reports_meta].length == 0
      end
      data = s3_manager.fetch_data(:ALL_MIGRATION_FAILED_DATA, nil, nil, false)
      %i[custom_reports default_reports].each do |key|
        return false unless  data[key] && !data[key][:reports_meta].nil? && data[key][:reports_meta].length == 0
      end
      true
    end

    def default_report_with_edit_params(default_report)
      @account_admin_user ||= fetch_account_admin_user
      default_report.merge!(
        {
          edit_params: {
            existingId: default_report[:existingId],
            isPublic: @should_make_report_public,
            ownedBy: {
              existingParentUserId: @account_admin_user.id,
              newParentUserId: @account_admin_user.id,
              firstName: @account_admin_user.first_name,
              lastName: @account_admin_user.last_name,
              email: @account_admin_user.email,
              language: @account_admin_user.language,
              timeZone: Export::CustomReports::Helpers::TimeZoneHelper.analytics_time_zone(@account_admin_user)
            }
          }
        }
      )
    end

    def fetch_account_admin_user
      account_managers = Account.current.account_managers
      active_user = account_managers.select { |user| user.active }.first
      if active_user.nil?
        non_active_user = account_managers.first
        Rails.logger.info("[RD]: No Active Account Manager for acc #{Account.current.id}, marking first non active account manager as current user #{non_active_user.id}")
        non_active_user
      else
        active_user
      end
    end

    def generate_dummy_error_payload(report_id, error)
      response = {}
      response[:totalReportsFailed] = 1
      response[:totalReportsEdited] = 0
      response[:failedReportsMeta] = []
      response[:failedReportsMeta] << {
        "reportMeta": {
          existingId: report_id
        },
        ErrorCode: 400,
        error: error.message,
        trace: error.backtrace
      }
      response
    end
    # rubocop:enable Metrics/AbcSize, MCop/CopDisableFinder
  end
end
