# frozen_string_literal: true
# USAGE:
# SidekiqWorker.enqueue(Export::CustomReports::Workers::ReportModificationWorker,
#                 {"account_id": <account_id>,
#                  "mode": <mode in which the worker should perform operations>,
#                  "batch_size": <batch_size>,
#                  "public_scope": <should the report from analytics end to be made public>,
#                  "schedule_state": true/false (indicates whether to activate schedules from analytics end)
#                  "custom_reports": [<custom_report_ids_from_product> (report ids which are present in migration success data will be picked among the ids passed)],
#                  "default_reports": [<view_report_ids_from_product> (report ids which are present in migration success data will be picked among the ids passed)] })

module Export::CustomReports::Workers
  class ReportModificationWorker < BaseWorker
    sidekiq_options queue: :custom_report_migration, retry: 0, backtrace: true
    # rubocop:disable Metrics/MethodLength, Metrics/CyclomaticComplexity, MCop/CopDisableFinder, Metrics/AbcSize

    def prepare_processing(args)
      @account = Account.current
      return false if @account.nil? || NewFeature.greater_than?(:freshvisuals, @account.id)
      init_params = {}
      parse_args(args, init_params)
      @update_worker = Export::CustomReports::Helpers::ReportUpdateHelper::ReportUpdator.new(init_params)
      true
    end

    def perform(args)
      begin
        return if !prepare_processing(args)
        params = []
        case @mode
        when :DEBUG_MODE
          params = [false, :ALL_MIGRATION_SUCCESS_DATA, true, false, false]
        when :ALL_OPERATION_ON_ALL_REPORTS
          params = [true, :ALL_MIGRATION_SUCCESS_DATA, true, true, true]
        when :ALL_OPERATION_ON_CR_ONLY
          params = [true, :CR_MIGRATION_SUCCESS_DATA, true, true, true]
        when :ALL_OPERATION_ON_DR_ONLY
          params = [true, :DR_MIGRATION_SUCCESS_DATA, true, true, true]
        when :EDIT_ONLY
          params = [true, :ALL_MIGRATION_SUCCESS_DATA, true, false, false]
        when :DISABLE_REPORT_SCHEDULES
          params = [false, :CR_MIGRATION_SUCCESS_DATA, false, true, false]
        when :DISABLE_REPORTS
          params = [false, :CR_MIGRATION_SUCCESS_DATA, false, false, true]
        when :ALL_DISABLE_OPERATIONS
          params = [false, :CR_MIGRATION_SUCCESS_DATA, false, true, true]
        when :RETRY_ALL_UPDATION_FAILED
          params = [true, :ALL_UPDATION_FAILED_DATA, true, true, true]
        when :RETRY_CR_UPDATION_FAILED
          params = [true, :CR_UPDATION_FAILED_DATA, true, false, false]
        when :RETRY_DR_UPDATION_FAILED
          params = [true, :DR_UPDATION_FAILED_DATA, true, false, false]
        when :RETRY_CR_UPDATION_FAILED_AND_DISABLE_REPORTS
          params = [true, :CR_UPDATION_FAILED_DATA, true, false, true]
        when :RETRY_CR_UPDATION_FAILED_AND_DISABLE_SCHEDULES
          params = [true, :CR_UPDATION_FAILED_DATA, true, true, false]
        when :RETRY_DR_UPDATION_FAILED_AND_DISABLE_REPORTS
          params = [true, :DR_UPDATION_FAILED_DATA, true, false, true]
        when :RETRY_DR_UPDATION_FAILED_AND_DISABLE_SCHEDULES
          params = [true, :DR_UPDATION_FAILED_DATA, true, true, false]
        when :DELETE_ANALYTIC_REPORTS
          delete_worker = Export::CustomReports::Helpers::ReportUpdateHelper::ReportRemover.new(args[:s3_storage_only])
          delete_worker.clear_all_migrated_reports
        when :EXPAND_ANALYTICS_PERMISSIONS
          Export::CustomReports::Helpers::RoleMigrationHelper.expand_analytics_permissions
        when :MIGRATE_REPORT_PERMISSIONS
          # added this mode for testing, actual implementation is along with report deprecation part
          Export::CustomReports::Helpers::RoleMigrationHelper.migrate_report_permissions
        end
        @update_worker.process_report_updation(params[0], params[1], params[2], params[3], params[4]) if params.present?
        Rails.logger.info("updation execution done for account #{@account.id} and data pushed to s3")
      ensure
        Export::CustomReports::Helpers::AuthHelper.clear_thread_instance
        Account.reset_current
      end
    end

    private

    def parse_args(args, params = {})
      @mode = args[:mode].to_sym || :ALL_OPERATION_ON_ALL_REPORTS
      params[:batch_size] = args[:batch_size].to_i.between?(1, 25) ? args[:batch_size] : 25
      params[:reports_data] = construct_reports_data(args)
      params[:file_path] = args[:file_path]
      params[:schedule_state] = !!args[:schedule_state]
      params[:public_scope] = !!args[:public_scope]
      params[:s3_storage_only] =  args[:s3_storage_only]
    end

    def construct_reports_data(args)
      reports_data = {}
      reports_data[:custom_reports] = args[:custom_reports] || []
      reports_data[:default_reports] = args[:default_reports] || []
      reports_data
    end
    # rubocop:enable Metrics/MethodLength, Metrics/CyclomaticComplexity, MCop/CopDisableFinder, Metrics/AbcSize
  end
end
