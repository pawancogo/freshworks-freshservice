# frozen_string_literal: true
class Cmdb::ProbeScheduledReport < BaseWorker
  sidekiq_options queue: :probe_reports

  attr_accessor :probe, :account

  REPORT_FILES = %w(summary device_errors domain_summary iprange_summary)
  ACTIVE_STATES = [ Itil::Probe::STATUS[:active], Itil::Probe::STATUS[:enabled] ]

  def perform(args)
    args.symbolize_keys!
    @account = Account.current
    @probe = account.probes.find(args[:probe_id]) rescue nil
    (Rails.logger.error "Scheduled Probe Report: Given probe ID #{args[:probe_id]} not found for account #{account.id}" and return) if probe.nil?
    (Rails.logger.info("Scheduled Probe Report: Given probe ID #{args[:probe_id]} is not active") and return) unless ACTIVE_STATES.include?(probe.status)
    (Rails.logger.error "Scheduled Probe Report: Given probe ID #{args[:probe_id]} is deleted for account #{account.id}" and return) if probe.deleted.eql?(true)
    Cmdb::ProbeMailer.scheduled_report(options).deliver_custom
    remove_files
  end

  private

  REPORT_FILES.each do |file|
    define_method("#{file}_file") do
      path = eval "#{file}_path"
      CloudAdapter::Storage.read(path, S3_CONFIG[:assets_discovery_bucket])
    end
  end

  REPORT_FILES.each do |file|
    define_method("#{file}_path") do
      extension = file.eql?('summary') ? 'json' : 'csv'
      "probe_email_reports/#{account.id}/#{probe.id}/#{file}.#{extension}"
    end
  end

  REPORT_FILES.each do |file|
    define_method("#{file}_exists?") do
      path = eval "#{file}_path"
      CloudAdapter::Storage.exists?(path, S3_CONFIG[:assets_discovery_bucket])
    end
  end

  def remove_files
    REPORT_FILES.each do |file|
      path = eval "#{file}_path"
      CloudAdapter::Storage.delete(path, S3_CONFIG[:assets_discovery_bucket]) if eval "#{file}_exists?"
    end
  end

  def options
    summary = summary_exists? ? JSON.parse(CloudAdapter::Storage.read(summary_path, S3_CONFIG[:assets_discovery_bucket])) : ''
    { account: account, probe: probe, summary: summary, files: retrieve_files, to_emails: probe.report_recipients }
  end

  def retrieve_files
    file_hash = HashWithIndifferentAccess.new
    file_hash[:device_errors] = device_errors_file if device_errors_exists?
    file_hash[:domain_summary] = domain_summary_file if !probe.sccm? && domain_summary_exists?
    file_hash[:iprange_summary] = iprange_summary_file if !probe.sccm? && iprange_summary_exists?
    file_hash
  end
end
