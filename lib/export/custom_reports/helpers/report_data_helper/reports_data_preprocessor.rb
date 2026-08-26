# frozen_string_literal: true
class Export::CustomReports::Helpers::ReportDataHelper::ReportsDataPreprocessor
  attr_accessor :migration_cr_success_data, :migration_dr_success_data

  def migration_failure_report_map
    @migration_failure_data_reports_map
  end

  def migration_success_report_map
    @migration_success_data_cr_map
  end

  protected

  attr_accessor :s3_storage_only

  def initialize(s3_storage_only = false)
    @s3_storage_only = s3_storage_only
    populate_data
  end

  def populate_data
    s3_manager = Export::CustomReports::Helpers::S3ApiHelper
    @migration_cr_success_data = s3_manager.fetch_data(s3_manager.s3_cr_migration_success_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    @migration_dr_success_data = s3_manager.fetch_data(s3_manager.s3_dr_migration_success_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    @migration_cr_failure_data = s3_manager.fetch_data(s3_manager.s3_cr_migration_failure_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    @migration_dr_failure_data = s3_manager.fetch_data(s3_manager.s3_dr_migration_failure_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    init_data
  end

  def init_data
    raise 'method not implemented'
  end

  def process_data(pkey, key, data, final_data)
    final_data[key.to_sym] = {}
    return if data.nil? || data[:reports_meta].nil?
    data[:reports_meta].each do |report|
      final_data[key.to_sym][report[pkey]] = report
    end
  end
end
