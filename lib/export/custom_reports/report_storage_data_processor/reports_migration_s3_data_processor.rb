# frozen_string_literal: true
class Export::CustomReports::ReportStorageDataProcessor::ReportsMigrationS3DataProcessor < Export::CustomReports::ReportStorageDataProcessor::ReportsS3DataProcessorHelper
  # rubocop:disable Metrics/AbcSize, MCop/CopDisableFinder
  # worker_mode
  # 1 => custom_reports, 2 => default_reports
  def initialize(worker_mode, s3_storage_only)
    super(s3_storage_only)
    data_helper = Export::CustomReports::Helpers::ReportDataHelper::AnalyticMigrationDataHelper.new(s3_storage_only)
    @mode_key = (worker_mode == Export::CustomReports::Constants::Common::REPORT_MIGRATION_WORKER_MODES[:custom_reports_migration_worker]) ? :custom_reports : :default_reports
    @migration_success_data = data_helper.migration_success_report_map.clone
    @migration_failure_data = data_helper.migration_failure_report_map.clone
    migration_success_data[mode_key] = {} if migration_success_data[mode_key].nil?
    migration_failure_data[mode_key] = {} if migration_failure_data[mode_key].nil?
  end

  # input for this function will be following:
  # for one report, after migration its response would be sent along with the report_id and the migrated report.
  # This function accumulates the following:
  # 1. successfully migrated report to @migration_success_data
  # 2. failed migration reports to @migration_failure_data
  def split_success_and_failure(cr_id, response, migrated_report = nil, schedule = nil)
    migration_failure_data[@mode_key].delete(cr_id) if migration_failure_data[@mode_key][cr_id].present?
    if response['totalReportsFailed'] > 0
      return if response['failedReportsMeta'][0]['ErrorCode'] == 1001 && response['failedReportsMeta'][0]['ErrorMessage']&.include?("'#{response['failedReportsMeta'][0]&.dig('reportMeta', 'name')}' is already taken")
      migration_failure_data[@mode_key][cr_id] = {
        itil_custom_reports_id: cr_id,
        error_meta: response['failedReportsMeta'][0]
      }
    else
      widget_arr = []
      schedules = []
      if !!migrated_report
        migrated_report['widgets'].each do |widget|
          widget_arr << widget['existingId']
        end
        schedules << schedule.id if schedule.present?
      end
      # migration successful
      migration_success_data[@mode_key][cr_id] = {
        itil_custom_reports_id: cr_id,
        existingId: response['newReportIds'][0],
        analytics_creation_time: DateTime.now.strftime('%Q').to_i,
        widgets: widget_arr,
        migrated_schedules: schedules
      }
    end
  rescue => e
    migration_failure_data[cr_id] = {
      itil_custom_reports_id: cr_id,
      at_error_code: e.message,
      migration_response: response
    }
    Rails.logger.info("#Error occurred for custom_report '#{cr_id}':\n#{e.message}\n#{e.backtrace}")
  end

  # dump the accumulated data to s3.
  #
  def dump_data_to_s3
    begin
      data = {}
      data[:success_data] = {}
      data[:failure_data] = {}
      account_obj = {
        account_id: Account.current.id
      }
      data[:success_data][mode_key] = account_obj.clone
      data[:failure_data][mode_key] = account_obj.clone
      data[:success_data][mode_key][:reports_meta] = []
      data[:failure_data][mode_key][:reports_meta] = []
      populate_dump_data(data)
      data[:success_data][@mode_key][:total_reports] = data[:success_data][@mode_key][:reports_meta].length
      data[:failure_data][@mode_key][:total_reports] = data[:failure_data][@mode_key][:reports_meta].length
      push_data_to_s3(data)
    rescue => e
      Rails.logger.error("There was an error while pusing data to s3 \n #{e.message} \n #{e.backtrace}")
    end
  end

  protected

  def get_success_dir(key)
    (key == 'custom_reports') ? s3_manager.s3_cr_migration_success_path : s3_manager.s3_dr_migration_success_path
  end

  def get_failure_dir(key)
    (key == 'custom_reports') ? s3_manager.s3_cr_migration_failure_path : s3_manager.s3_dr_migration_failure_path
  end

  private

  attr_accessor :migration_success_data, :migration_failure_data, :mode_key

  def populate_dump_data(data)
    migration_success_data[mode_key].each do |_key, value|
      data[:success_data][mode_key][:reports_meta] << value
    end
    migration_failure_data[mode_key].each do |_key, value|
      data[:failure_data][mode_key][:reports_meta] << value
    end
  end
  # rubocop:enable Metrics/AbcSize, MCop/CopDisableFinder
end
