# frozen_string_literal: true
class Export::CustomReports::Helpers::ReportDataHelper::AnalyticUpdationDataHelper < Export::CustomReports::Helpers::ReportDataHelper::ReportsDataPreprocessor
  attr_accessor :updation_cr_success_data, :updation_dr_success_data, :updation_cr_failure_data, :updation_dr_failure_data, :migration_cr_failure_data, :migration_dr_failure_data

  def updation_success_analytic_report_map
    @updation_success_data_analytics_map
  end

  def update_failure_analytic_report_map
    @updation_failure_data_analytics_map
  end

  def migration_success_analytic_report_map
    @migration_success_data_analytics_map
  end

  def migration_success_report_map
    @migration_success_data_cr_map
  end

  protected

  def init_data
    s3_manager = Export::CustomReports::Helpers::S3ApiHelper
    @updation_cr_success_data = s3_manager.fetch_data(s3_manager.s3_cr_updation_success_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    @updation_cr_failure_data = s3_manager.fetch_data(s3_manager.s3_cr_updation_failure_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    @updation_dr_success_data = s3_manager.fetch_data(s3_manager.s3_dr_updation_success_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    @updation_dr_failure_data = s3_manager.fetch_data(s3_manager.s3_dr_updation_failure_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    init_data_processing
  end

  def init_data_processing
    process_migration_success_data
    process_updation_success_data
    process_updation_failure_data
  end

  def process_migration_success_data
    @migration_success_data_analytics_map = {}
    @migration_success_data_cr_map = {}
    process_data(:existingId, 'custom_reports', @migration_cr_success_data, @migration_success_data_analytics_map)
    process_data(:existingId, 'default_reports', @migration_dr_success_data, @migration_success_data_analytics_map)
    process_data(:itil_custom_reports_id, 'custom_reports', @migration_cr_success_data, @migration_success_data_cr_map)
    process_data(:itil_custom_reports_id, 'default_reports', @migration_dr_success_data, @migration_success_data_cr_map)

  end

  def process_updation_failure_data
    @updation_failure_data_analytics_map = {}
    process_data(:existingId, 'custom_reports', @updation_cr_failure_data, @updation_failure_data_analytics_map)
    process_data(:existingId, 'default_reports', @updation_dr_failure_data, @updation_failure_data_analytics_map)
  end

  def process_updation_success_data
    @updation_success_data_analytics_map = {}
    process_data(:existingId, 'custom_reports', @updation_cr_success_data, @updation_success_data_analytics_map)
    process_data(:existingId, 'default_reports', @updation_dr_success_data, @updation_success_data_analytics_map)
  end
end
