class DestroyFeatureData < BaseWorker
  
	include DropFeatureDataMethods
	
	sidekiq_options queue: :destroy_feature_data

	def perform(args)
		date = Date.today
		date_today = date.to_time.to_i
		result = {}
		
		Saas::SubscriptionActions::DATA_RETENTION_FEATURES.each do |feature|
			accounts = []
			redis_key = Itil::RedisKeys.const_get("#{feature.upcase}_DATA_DROP")
			redis_arr = get_others_sorted_key(redis_key,date_today,date_today)
			redis_arr.each do |account_id|
				acc_id = account_id.to_i
				begin
					Sharding.select_shard_of(acc_id) do
						account = Account.fetch_by_id(acc_id)
						next unless account
						account.make_current 
						remove_others_sorted_key(redis_key,acc_id) and next if account.features_included?(feature)
						User.find_by(account_id: account.id, user_role: User::USER_TYPE_CODE[:system_user]).make_current if User.current.blank?
						send("drop_#{feature}_data", account, true) # delete_forever - true
						remove_others_sorted_key(redis_key,acc_id)
						accounts << acc_id
					end
				rescue => e
					NewRelic::Agent.notice_error(e, {:account_id => acc_id} )
				ensure
					User.reset_current
				end
			end
			result[redis_key] = accounts
		end
		Rails.logger.info "[DESTROY_FEATURE_DATA]#{result.inspect}"
	end


end