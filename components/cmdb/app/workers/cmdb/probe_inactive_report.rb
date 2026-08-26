# frozen_string_literal: true
class Cmdb::ProbeInactiveReport < BaseWorker
  sidekiq_options queue: :probe_reports

  DEFAULT_INACTIVE_WAITING_DAYS = 2

  def perform(args = {})
    account = Account.current
    account.probes.where(deleted: false, status: [Itil::Probe::STATUS[:active], Itil::Probe::STATUS[:enabled]]).each do |probe|
      begin
        next if !reports_supported?(probe) || active?(probe)
        probe.update(status: Itil::Probe::STATUS[:inactive])
        trigger_mail(probe) if inactive_report_enabled?(probe)
      rescue => e
        Rails.logger.error "ProbeInactiveReport: account: #{ account.id }, probe: #{ probe.id }, error: #{ e.message }"
      end
    end
  end

  private

  def trigger_mail(probe)
    inactive_days = probe.reports_configuration.dig('send_inactive_report', 'report_days') || DEFAULT_INACTIVE_WAITING_DAYS
    Cmdb::ProbeMailer.inactive_report(account: Account.current, probe: probe, inactive_days: inactive_days).deliver_custom
  end

  def reports_supported?(probe)
    Gem::Version.new(probe.version) >= Cmdb::Discovery::Constants::PROBE_REPORT_VERSION
  end

  def inactive_report_enabled?(probe)
    probe.reports_configuration.dig('send_inactive_report', 'is_enabled')
  end

  def active?(probe)
    day_difference = (Time.zone.now.utc - probe.last_refreshed.utc).to_i / (86400) # 86400 - 24 * 60 * 60 seconds in a day
    report_trigger_time = probe.reports_configuration.dig('send_inactive_report', 'report_days') || DEFAULT_INACTIVE_WAITING_DAYS
    day_difference < report_trigger_time.to_i
  end
end
