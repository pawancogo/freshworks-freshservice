class PerformScheduleByTimeZone < BaseWorker

		include Reports::Constants
		sidekiq_options queue: :scheduler
		
		def perform(args)
			args.symbolize_keys!
			time_zones = TIMEZONES_BY_UTC_TIME[args[:hour]]
			Sharding.execute_on_all_shards do
				Sharding.run_on_replica do
					Account.joins(:subscription).current_pod.where("time_zone in (?) and subscriptions.state In ('trial','active') ", time_zones).find_each(:batch_size => 500) do |account|
							account.make_current
							schedules = account.schedules.running_schedules
	   						schedules.each do |sd|
	   							begin
	   								time_zone = sd.user ? sd.user.time_zone : account.time_zone
			   						if(sd.next_schedule_time)
			   							next_run_time = sd.next_schedule_time.in_time_zone(time_zone)
			   							current_time = Time.zone.now.in_time_zone(time_zone)
				   						if(next_run_time < (current_time + 1.day))
				   							sd.remove_job
				   							if(next_run_time < current_time) # We will process the old job and after process update the next schedule time and re-register to kairos
				   								SidekiqWorker.enqueue(PerformSchedule, { account_id: sd.account_id, schedule_id: sd.id})
				   							elsif((next_run_time > current_time) && (next_run_time < (current_time + 1.day )))
											    kairos_args = {method: 'enque_job'.freeze, id: sd.id , scheduled_time: next_run_time.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: sd.account_id, to_invoke: 'itil_scheduler'} }
											    SidekiqWorker.enqueue(Scheduler::KairosScheduler, kairos_args)
				   							end
				   							job_id = "FS_ITIL_SCHEDULER_#{sd.account_id}_#{sd.id}"
				   						end
								    end
								    Sharding.run_on_primary do
									    schedule_data = sd.period.schedule_data
									    sd.period.update_attribute(:schedule_data, schedule_data.merge!({job_id: job_id}))
								    end
			   					rescue => e
			   						NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Error occurred during enqueing/removing a schedule .\n#{e.message}", :schedule_id=>sd.id, :account_id =>sd.account_id}})
			   					end
						    end
		   					Account.reset_current_account
					end
				end
			end
		end
end
