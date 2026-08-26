# frozen_string_literal: true
class Cmdb::SoftwareUsageWorker < BaseWorker
  sidekiq_options queue: :scan_agent

  include Cmdb::Client::DiscoveryErrors

  def perform(args)
    account = Account.current
    scan_agent = account.scan_agents.find(args[:scan_agent_id])
    return if scan_agent.status == Itil::ScanAgent::STATUS_CODES[:uninstalled_successfully]
    ci = Cmdb::ConfigItem.find(scan_agent.config_item_id)
    raise TrashedCiUpdateError.new('Could not update software usage data for deleted ci through scan agent.') if ci.deleted # || ci.disabled
    Cmdb::SoftwareUsageService.new(account, ci, args[:params]).add_software_usage_data
  rescue => e
    log_error(e, args)
  ensure
    scan_agent.update(ci_display_id: ci.display_id, config_item_id: ci.id, updated_at: Time.now) if ci
  end

  def log_error(error, args)
    if error.kind_of?(DiscoveryError)
      Rails.logger.error "Error during software sync for the account #{Account.current.full_domain} - #{error.message}"
    else
      NewRelic::Agent.notice_error(error, {account_id: Account.current.id, description: 'Error while updating software usage data through scan agent.'})
    end
  end
end
