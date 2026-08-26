class StopProjectTimer < BaseWorker

	sidekiq_options :queue => :project_time_sheets_queue

	def perform(args)
		begin
			timer_ids = args[:timer_ids]
			Helpdesk::TimeSheet.where(id: timer_ids).find_in_batches do |timers|
				timers.each do |timer|
					timer.update_columns timer_running: false, time_spent: calculate_time_spent(timer)
				end
			end
		rescue => e
			NewRelic::Agent.notice_error(e)
     		puts "Error  ::#{e.message}\n#{e.backtrace.join("\n")}"
		end
	end

	def calculate_time_spent(timer)
		time = timer.time_spent.to_i
    	time += (Time.zone.now.to_time - timer.start_time.to_time).abs.round if timer.start_time
    	time
	end

end