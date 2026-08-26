# frozen_string_literal: true
class Export::CustomReports::ReportStorageDataProcessor::ReportsUpdateS3Manager < Export::CustomReports::ReportStorageDataProcessor::ReportsS3DataProcessorHelper
  # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, MCop/CopDisableFinder
  def initialize(s3_storage_only)
    super(s3_storage_only)
    @data_helper = Export::CustomReports::Helpers::ReportDataHelper::AnalyticUpdationDataHelper.new(s3_storage_only)
    @updation_success_analytic_report_map = data_helper.updation_success_analytic_report_map || {}
    @updation_failure_analytic_report_map = data_helper.update_failure_analytic_report_map || {}
    @migration_success_data = data_helper.migration_success_analytic_report_map
  end

  # result format of this function:
  # { custom_reports: {
  #    success_data: {
  #   "account_id": 1,
  #   "reports_meta": [
  #     {
  #       "itil_custom_reports_id": 24,
  #       "existingId": 193321,
  #       "analytics_creation_time": 1644315830204,
  #       "widgets": []
  #     }
  #   ],
  #   "total_reports": 1
  # }, failure_data: {
  #   "account_id": 1,
  #   "reports_meta": [
  #     {
  #       "existingId": null,
  #       "error_response": {
  #         "reportMeta": "<error_detils>",
  #         "ErrorCode": 1007,
  #         "ErrorMessage": "Report ID:: null ISSUE Report ID cannot be empty ::"
  #       }
  #     }],
  #   "total_reports": 1
  # }
  # }
  # }

  def split_success_and_failure(responses)
    success_data = {}
    failure_data = {}
    %i[custom_reports default_reports].each do |key|
      response_data = responses[key]
      next if response_data.blank? || response_data.nil?
      success_data[key] = {}
      failure_data[key] = {}
      success_data[key][:account_id] = failure_data[key][:account_id] = Account.current.id
      success_data[key][:reports_meta] = []
      failure_data[key][:reports_meta] = []
      response_data.each do |response|
        process_success_response(response, key, success_data[key][:reports_meta])
        process_failure_response(response, key, failure_data[key][:reports_meta])
      end
      success_data[key][:total_reports] = success_data[key][:reports_meta].length()
      failure_data[key][:total_reports] = failure_data[key][:reports_meta].length()
    end
    {success_data: success_data, failure_data: failure_data}
  end

  def process_failure_response(response, key, final_data = [])
    return unless response[:totalReportsFailed] > 0
    response[:failedReportsMeta].each do |failed_report|
      failed_report_id = failed_report[:reportMeta][:existingId]
      updation_failure_analytic_report_map[key].delete(failed_report_id) if updation_failure_analytic_report_map[key][failed_report_id].present?
      object = migration_success_data[key][failed_report_id] || {}
      object[:existingId] = failed_report_id if object[:existingId].nil?
      object[:error_response] = failed_report
      final_data << object
    end
    updation_failure_analytic_report_map[key].each do |_key, value|
      final_data << value
    end
  end

  # steps done in this function
  #  1. get the processed migration success data
  #  2. pick the reports meta from migration success data
  #  3. if the report details present in migration failure data, remove it
  #  4. push the data to array
  #  5. repeat the above sequence from step 2 until all success data is processed
  #  6. return the data
  def process_success_response(response, key, final_data)
    begin
      reports_data = updation_success_analytic_report_map[key]
      if response[:totalReportsEdited] > 0
        response[:editedReportIds].each do |report_id|
          data = reports_data[report_id] || migration_success_data[key][report_id]
          reports_data.delete(report_id) if reports_data[report_id].present?
          updation_failure_analytic_report_map[key].delete(report_id) if updation_failure_analytic_report_map[key][report_id].present?
          data[:is_edit_done] = true
          final_data << data
        end
      end
      reports_data.each do |_key, value|
        final_data << value
      end
    rescue => e
      Rails.logger.error("An error occurred while forming success data #{e.message} #{e.backtrace}")
    end
  end

  def fetch_data(update_mode, file_path, report_data = nil, force_refresh = false)
    @data_helper = Export::CustomReports::Helpers::ReportDataHelper::AnalyticUpdationDataHelper.new if force_refresh
    return construct_data_to_process(report_data) if report_data.present?
    return Export::CustomReports::Helpers::S3ApiHelper.fetch_data(file_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only) if !file_path.nil?
    data = {}
    data[:custom_reports] = {}
    data[:default_reports] = {}
    case update_mode
    when :CR_MIGRATION_SUCCESS_DATA
      data[:custom_reports] = data_helper.migration_cr_success_data
    when :DR_MIGRATION_SUCCESS_DATA
      data[:default_reports] = data_helper.migration_dr_success_data
    when :ALL_MIGRATION_SUCCESS_DATA
      data[:custom_reports] = data_helper.migration_cr_success_data
      data[:default_reports] = data_helper.migration_dr_success_data
    when :ALL_UPDATION_FAILED_DATA
      data[:custom_reports] = data_helper.updation_cr_failure_data
      data[:default_reports] = data_helper.updation_dr_failure_data
    when :CR_UPDATION_FAILED_DATA
      data[:custom_reports] = data_helper.updation_cr_failure_data
    when :DR_UPDATION_FAILED_DATA
      data[:default_reports] = data_helper.updation_dr_failure_data
    when :ALL_MIGRATION_FAILED_DATA
      data[:custom_reports] = data_helper.migration_cr_failure_data
      data[:default_reports] = data_helper.migration_dr_failure_data
    end
    data
  end

  protected

  def get_success_dir(key)
    (key == 'custom_reports') ? s3_manager.s3_cr_updation_success_path : s3_manager.s3_dr_updation_success_path
  end

  def get_failure_dir(key)
    (key == 'custom_reports') ? s3_manager.s3_cr_updation_failure_path : s3_manager.s3_dr_updation_failure_path
  end

  private

  attr_accessor :data_helper, :updation_success_analytic_report_map, :updation_failure_analytic_report_map, :migration_success_data
  def construct_data_to_process(report_data)
    data = {}
    data[:custom_reports] = {}
    data[:custom_reports][:reports_meta] = []
    reports_map = data_helper.migration_success_report_map
    report_data[:custom_reports].each do |report|
      obj = reports_map[:custom_reports][report]
      next if obj.nil?
      data[:custom_reports][:reports_meta] << obj
    end
    data[:default_reports] = {}
    data[:default_reports][:reports_meta] = []
    report_data[:default_reports].each do |report|
      obj = reports_map[:default_reports][report]
      next if obj.nil?
      data[:default_reports][:reports_meta] << obj
    end
    data
  end
  # rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, MCop/CopDisableFinder
end
