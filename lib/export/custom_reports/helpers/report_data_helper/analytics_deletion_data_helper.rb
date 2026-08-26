# frozen_string_literal: true
class Export::CustomReports::Helpers::ReportDataHelper::AnalyticsDeletionDataHelper < Export::CustomReports::Helpers::ReportDataHelper::ReportsDataPreprocessor
  attr_accessor :migration_cr_failure_data, :migration_dr_failure_data, :updation_cr_success_data, :updation_cr_failure_data, :updation_dr_success_data, :updation_dr_failure_data

  def all_reports_data
    data = {
      custom_reports_migration_success: migration_cr_success_data,
      default_reports_migration_success: migration_dr_success_data,
      custom_reports_edit_success: updation_cr_success_data,
      default_reports_edit_success: updation_dr_success_data,
      custom_reports_migration_failure: migration_cr_failure_data,
      default_reports_migration_failure: migration_dr_failure_data,
      custom_reports_edit_failure: updation_cr_failure_data,
      default_reports_edit_failure: updation_dr_failure_data
    }
    data
  end

  def cr_migration_success_data
    migration_success_data
  end

  protected

  attr_accessor :migration_success_data

  def initialize(s3_storage_only)
    @s3_storage_only = s3_storage_only
    populate_data
  end

  def init_data
    s3_manager = Export::CustomReports::Helpers::S3ApiHelper
    @updation_cr_success_data = s3_manager.fetch_data(s3_manager.s3_cr_updation_success_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    @updation_cr_failure_data = s3_manager.fetch_data(s3_manager.s3_cr_updation_failure_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    @updation_dr_success_data = s3_manager.fetch_data(s3_manager.s3_dr_updation_success_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    @updation_dr_failure_data = s3_manager.fetch_data(s3_manager.s3_dr_updation_failure_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    prepare_migration_success_data
  end

  def prepare_migration_success_data
    @migration_success_data = {
      custom_reports: migration_cr_success_data,
      default_reports: migration_dr_success_data
    }
  end
end
