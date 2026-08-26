class ContractStatusUpdaterTz < BaseWorker
		sidekiq_options queue: :contract_by_time_zone
		include Reports::Constants

		def perform(args)
			args.symbolize_keys!
			time_zones = TIMEZONES_BY_UTC_TIME[args[:hour]]
			Sharding.execute_on_all_shards do
				Sharding.run_on_replica do
					Account.current_pod.active_accounts.where(time_zone: time_zones).find_each(batch_size: 500) do |account|
						SidekiqWorker.enqueue(ContractStatusUpdater, account_id: account.id) if account.features_included?(:contract)
					end
				end
			end
		end
	
end