module Catalog::TaskSchedulerMethods	
 	
 	def schedule_args(account, from, to, sr_id, reminder = false, team)
		to = to.utc
		from = from.utc
 		webhook_url = "https://#{TaskSchedulerConfig["domain"]}/scheduled_task/loaner_reminder?auth_key=#{generate_jwt_token}"
 		Time.use_zone('UTC') do
			if reminder
				duration = (to - from) / (60 * 60)
				if duration > 48
					schedule_time = to - 1.day
				elsif duration > 4 and duration < 48
					schedule_time = to - 2.hours
				else
					schedule_time = to - 10.minutes
				end
				if schedule_time < Time.zone.now
					schedule_time = get_schedule_time(to)
					reminder = false
				end
			else
				schedule_time = get_schedule_time(to)
			end
			payload = {'account_id' => account.id, 'ticket_id' => sr_id, 'reminder' => reminder}
	 		{method: :schedule_task, job_id: get_job_id(sr_id, team), payload: payload, webhook_url: webhook_url, schedule_time: schedule_time.utc.iso8601 }
	 	end
 	end

 	def delete_args(account,sr_id,team)
 		{method: :delete_task, job_id: get_job_id(sr_id,team)}
 	end

 	private

 	def get_schedule_time(to)
 		if Time.zone.now < to
 			schedule_time = to + 1.day
 		else
			count = ((Time.zone.now - to)/1.day).to_i + 1
			schedule_time = to + (1.day * count)
 		end
 	end

 	def generate_jwt_token
		JWT.encode({}, TaskSchedulerConfig["callback_secret"], 'HS256')
	end

	def get_job_id(sr_id, team)
		TaskSchedulerConfig["job_id"][team]+"#{Account.current.id}_#{sr_id}"
	end
	
end
