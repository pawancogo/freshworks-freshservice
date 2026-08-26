class PerformSchedule < BaseWorker

	sidekiq_options queue: :scheduler
		
	def perform(args)
		args.symbolize_keys!
		account = Account.current
		schedule = account.schedules.running_schedules.exclude_archived_inactive_ws.find_by(id: args[:schedule_id])
		return unless schedule
		begin
			handler_klass = schedule.handler_class
			handler_klass.constantize.new(schedule).perform
			schedule.last_run_time = schedule.next_schedule_time
			schedule.total_count_of_occurrences = schedule.total_count_of_occurrences ? schedule.total_count_of_occurrences + 1 : 1
			schedule.save!
		rescue => e
			error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
			Rails.logger.error "Scheduler Exception While Log Updating Next Schedule Account ID: #{account.id} Schedule ID: #{args[:schedule_id]} \n#{error_msg}"
			Rails.logger.error "Scheudle #{schedule.id}'s  Next Scheduled Time: #{schedule.next_schedule_time} Last Run Time: #{schedule.last_run_time} "
			send_error_notification(error_msg, I18n.t('admin.home.index.schedules'), account.id)
		end
	end

  private

	def send_error_notification(error, process, prod_account_id)
		domain = Account.current.full_domain if Account.current.present?
		topic = SNS["scheduler_notification_topic"]
		subject = "Error while processing #{process} for production account #{prod_account_id}"
		message = "Scheduler :\n#{process} failure \nProduction account id: #{prod_account_id} \n Domain: #{domain}\n\n#{error}}"
		DevNotification.publish(topic, subject, message)
	end
end