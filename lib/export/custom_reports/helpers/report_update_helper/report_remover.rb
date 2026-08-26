# frozen_string_literal: true

class Export::CustomReports::Helpers::ReportUpdateHelper::ReportRemover
  def initialize(s3_storage_only)
    @account = Account.current
    @s3_manager = Export::CustomReports::ReportStorageDataProcessor::ReportsDeletionS3Manager.new(s3_storage_only)
  end

  def clear_analytic_reports(report_data = {})
    data = s3_manager.migration_success_data
    %i[custom_reports default_reports].each do |key|
      migrated_report_ids = []
      key_success_data = data[key].present? ? data[key][:reports_meta] : [];
      next if key_success_data.blank?
      supplied_report_ids = report_data.present? ? report_data[key] : [];
      if supplied_report_ids.blank?
        migrated_report_ids = key_success_data.collect { |r| r[:existingId] }
      else
        migrated_report_ids = key_success_data.collect { |r| r[:existingId] if supplied_report_ids.include?(r[:itil_custom_reports_id]) }.compact
      end
      delete_migrated_reports(key, migrated_report_ids, supplied_report_ids)
    end
  end
  alias :clear_all_migrated_reports :clear_analytic_reports
  alias :clear_supplied_migrated_reports :clear_analytic_reports

  private

  attr_accessor :s3_manager

  def resolve_custom_reports_id(key, analytic_report_ids = [])
    reports_data = s3_manager.migration_success_data
    return reports_data[key].present? ? reports_data[key][:reports_meta].select { |r| analytic_report_ids.include? r[:existingId] }.map { |r| r[:itil_custom_reports_id] } : [];
  end

  def clean_deleted_reports_from_storage(key, response, payload_length, report_ids)
    if response[:TotalDeletedReportMeta] == payload_length && report_ids.blank?
      s3_manager.delete_reports_from_s3(key, report_ids)
      # if some of the specified reports are deleted in analytics and other deletions failed
    else
      if report_ids.present?
        failed_report_ids = response[:failedReportMetaIds].map { |r| r['id'] }
        report_ids -= resolve_custom_reports_id(key, failed_report_ids)
      else
        report_ids = resolve_custom_reports_id(key, response[:deletedReportMetaIds])
      end
      return if report_ids.blank?
      s3_manager.delete_reports_from_s3(key, report_ids)
    end
  end

  def delete_reports_from_analytics(analytics_delete_payload)
    Export::CustomReports::Helpers::AnalyticsRequestHelper.delete_analytic_report(nil, analytics_delete_payload)
  end

  def delete_migrated_reports(key, payload, report_ids = [])
    Rails.logger.info("Provided report ids are not part of migration, hence skipping deletion #{report_ids}") and return if payload.blank? && report_ids.present?
    response = {
      failedReportMetaIds: [],
      TotalDeletedReportMeta: 0,
      deletedReportMetaIds: []
    }
    payload.each_slice(25) do |payload_batch|
      batch_response = delete_reports_from_analytics(payload_batch).deep_symbolize_keys
      response[:failedReportMetaIds] = response[:failedReportMetaIds] + batch_response[:failedReportMetaIds]
      response[:deletedReportMetaIds] = response[:deletedReportMetaIds] + batch_response[:deletedReportMetaIds]
      response[:TotalDeletedReportMeta] = response[:TotalDeletedReportMeta] + batch_response[:TotalDeletedReportMeta]
    end
    Rails.logger.info("Deletion response for deleting analytic reports for #{Account.current.id}: #{response}")
    clean_deleted_reports_from_storage key, response, payload.length, report_ids
  end
end
