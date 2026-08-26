# frozen_string_literal: true
class Export::CustomReports::Helpers::ReportDataHelper::AnalyticMigrationDataHelper < Export::CustomReports::Helpers::ReportDataHelper::ReportsDataPreprocessor
  attr_accessor :migration_cr_success_data, :migration_dr_success_data, :migration_cr_failure_data, :migration_dr_failure_data

  def migration_failure_report_map
    @migration_failure_data_reports_map
  end

  def migration_success_report_map
    @migration_success_data_cr_map
  end

  protected

  def initialize(s3_storage_only)
    super(s3_storage_only)
  end

  def init_data
    process_migration_success_data
    process_migration_failure_data
  end

  def process_migration_success_data
    @migration_success_data_cr_map = {}
    process_data(:itil_custom_reports_id, 'custom_reports', @migration_cr_success_data, @migration_success_data_cr_map)
    process_data(:itil_custom_reports_id, 'default_reports', @migration_dr_success_data, @migration_success_data_cr_map)
  end

  def process_migration_failure_data
    @migration_failure_data_reports_map = {}
    process_data(:itil_custom_reports_id, 'custom_reports', @migration_cr_failure_data, @migration_failure_data_reports_map)
    process_data(:itil_custom_reports_id, 'default_reports', @migration_dr_failure_data, @migration_failure_data_reports_map)
  end
end
