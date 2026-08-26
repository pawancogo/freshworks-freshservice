class Asset::AssetNotificationByTimeZone < BaseWorker
		
			include Reports::Constants
			include Itil::EmailNotificationConstants

			sidekiq_options queue: :asset_notification_by_time_zone

			HARDWARE_DETAILS = { :notification_type => HARDWARE_ASSET_EXPIRY_NOTIFICATION, 
								:ci_type_name => "hardware", 
								:ci_type_field_name => "warranty_expiry_date" }

			SOFTWARE_DETAILS = { :notification_type => SOFTWARE_ASSET_EXPIRY_NOTIFICATION, 
								:ci_type_name => "software", 
								:ci_type_field_name => "license_expiry_date" }
			
			def perform(args)
				
				args.symbolize_keys!
				if(args[:notification_type] == HARDWARE_ASSET_EXPIRY_NOTIFICATION)
					details = HARDWARE_DETAILS
				elsif(args[:notification_type]== SOFTWARE_ASSET_EXPIRY_NOTIFICATION)
					details = SOFTWARE_DETAILS
				end	
				time_zones = TIMEZONES_BY_UTC_TIME[args[:hour]]
				Sharding.execute_on_all_shards do
					Sharding.run_on_replica do
						Account.current_pod.active_accounts.joins(:features).where(["time_zone in (?) and features.type = 'CmdbFeature'",
							time_zones]).find_each(batch_size: 500) do |account|
								id, Time.zone = account.id, account.time_zone
								SidekiqWorker.enqueue(Asset::AssetNotification, {notification_type: details[:notification_type], 
									ci_type_name: details[:ci_type_name], ci_type_field_name: details[:ci_type_field_name], 
									job_date: args[:date], account_id: account.id })
						end
					end
				end
			end
end
