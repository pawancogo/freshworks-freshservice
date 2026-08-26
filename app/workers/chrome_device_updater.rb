class ChromeDeviceUpdater < BaseWorker
  sidekiq_options queue: :chrome_device_updater

  def perform(args)
    # This will iterate through all the google accounts available and call Itil::Client::ChromeOsDiscovery
    account = Account.current
    google_accounts = (args[:google_account_id] ? Array(account.google_accounts.find_by(id: args[:google_account_id])) : Integrations::GoogleAccount.find_all_installed_google_accounts(account.id, Integrations::Constants::APP_NAMES[:"chrome-connector"]))
    google_accounts.each do |google_account|
      next if google_account.last_sync_status[:status] == :syncing && args[:page_token].nil? && args[:batch_number].nil?
      if google_account.last_sync_status[:status] != :syncing
        google_account.last_sync_status = { :status => :syncing }
        google_account.save
      end
      batch_number = args[:batch_number] || 1
      chrome_discovery = Integrations::ChromeOsDiscovery.new(google_account)
      page_token, retry_count = args[:retry] ? [chrome_discovery.retrieve_pageToken(batch_number), args[:retries]] : [args[:page_token], 0]
      next if args[:retry] && page_token.nil?
      discovery_response = chrome_discovery.fetch(page_token, batch_number, retry_count)
      if discovery_response.present? && discovery_response[:status] == 200
        if discovery_response[:next_page_token].present?
          batch_number += 1
          SidekiqWorker.enqueue(ChromeDeviceUpdater, { :account_id => account.id, :google_account_id => google_account.id, :page_token => discovery_response[:next_page_token], :batch_number => batch_number})
        else
          google_account.last_sync_status = { :status => :success, :batch_no => batch_number } 
          google_account.last_sync_time = Time.zone.now
          google_account.save
        end
      end
    end
  end
end