# frozen_string_literal: true
class Export::CustomReports::ReportStorageDataProcessor::ReportsDeletionS3Manager < Export::CustomReports::ReportStorageDataProcessor::ReportsS3DataProcessorHelper
  def initialize(s3_storage_only)
    super(s3_storage_only)
    @data_processor = Export::CustomReports::Helpers::ReportDataHelper::AnalyticsDeletionDataHelper.new(s3_storage_only)
  end

  def delete_account_dir_from_s3(key)
    Export::CustomReports::Helpers::S3ApiHelper.remove_meta_dir("#{Export::CustomReports::Constants::S3Constants::S3_PREFIX}/#{key}/#{Account.current.id.to_s}", s3_storage_only)
  end

  def delete_reports_from_s3(key, custom_report_ids)
    if custom_report_ids.blank?
      delete_account_dir_from_s3(key)
      return
    end
    data = data_processor.all_reports_data
    update_s3(key, data, custom_report_ids)
  end

  def migration_success_data
    data_processor.cr_migration_success_data
  end

  protected

  attr_accessor :data_processor

  def success_dir(key)
    'custom_reports'.eql?(key) ? s3_manager.s3_cr_updation_success_path : s3_manager.s3_dr_updation_success_path
  end

  def failure_dir(key)
    'custom_reports'.eql?(key) ? s3_manager.s3_cr_updation_failure_path : s3_manager.s3_dr_updation_failure_path
  end

  private

  def update_s3(p_key, data, report_ids)
    return if data.nil?
    data.each do |key, value|
      next unless key.to_s.include? p_key.to_s
      if value.present? && value.key?('reports_meta'.to_sym)
        value[:reports_meta] = value[:reports_meta].reject { |report| report_ids.include? report[:itil_custom_reports_id] }
        value[:total_reports] = value[:reports_meta].length
        report_deletion_path = report_path(key)
        s3_manager.put_data(value, report_deletion_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
      end
    end
  end

  def report_path(type)
    report_path = ''
    case type.to_s
    when 'custom_reports_migration_success'
      report_path = s3_manager.s3_cr_migration_success_path
    when 'default_reports_migration_success'
      report_path = s3_manager.s3_dr_migration_success_path
    when 'custom_reports_edit_success'
      report_path = s3_manager.s3_cr_updation_success_path
    when 'default_reports_edit_success'
      report_path = s3_manager.s3_dr_updation_success_path
    when 'custom_reports_migration_failure'
      report_path = s3_manager.s3_cr_migration_failure_path
    when 'default_reports_migration_failure'
      report_path = s3_manager.s3_dr_migration_failure_path
    when 'custom_reports_edit_failure'
      report_path = s3_manager.s3_cr_updation_failure_path
    when 'default_reports_edit_failure'
      report_path = s3_manager.s3_dr_updation_failure_path
    end
    report_path
  end
end
