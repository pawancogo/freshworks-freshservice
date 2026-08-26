class ChromeDeviceFetcher < BaseWorker
		sidekiq_options queue: :chrome_device_fetcher

		def perform(args)
			#This will iterate through all the freshservice accounts where the Chromediscovery is enabled and call ChromeDeviceUpdater worker
      args.symbolize_keys!
      time_zones = Reports::Constants::TIMEZONES_BY_UTC_TIME[args[:hour]]
      time_zones = "(\"#{time_zones * '","'}\")"
      Sharding.run_on_all_replicas do
        Account.joins("inner join installed_applications on accounts.id = installed_applications.account_id 
          inner join subscriptions on subscriptions.account_id = accounts.id and subscriptions.state != 'suspended' 
          inner join applications on applications.id = installed_applications.application_id")
          .where("applications.name = 'chrome-connector' and accounts.time_zone in #{time_zones}")
          .find_each(batch_size: 300) do |account|
            next if account.itam_advanced?
            SidekiqWorker.enqueue(ChromeDeviceUpdater, { :account_id => account.id })
        end
      end
		end
end