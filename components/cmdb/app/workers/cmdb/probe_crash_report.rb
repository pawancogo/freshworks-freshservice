# frozen_string_literal: true
class Cmdb::ProbeCrashReport < BaseWorker
  sidekiq_options queue: :probe_reports

  attr_accessor :probe, :account

  def perform(args)
    @account = Account.current
    @probe = account.probes.find(args[:probe_id]) rescue nil
    (Rails.logger.error "CrashReport: Given probe ID #{args[:probe_id]} not found for account #{account.id}" and return) if probe.nil?
    args[:crash_params].symbolize_keys!
    keys_to_exclude = [:probe, :controller, :action, :format]
    Cmdb::ProbeMailer.crash_report(account: account, probe: probe, attachment: args[:crash_params].except(*keys_to_exclude).to_json).deliver_custom
  end
end
