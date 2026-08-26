module Itil::ApprovalReminderMethods

	def check_approval_reminders(options = {})
		if onboarding_or_offboarding?(self)
			employee_onboarding_notifications = Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE[demodulize(self)]
			if options[:actor_id].present?
				email_template  = email_form.email_template(options[:actor_id])
				update_reminder_schedule(reminder_needed?(self, false, { actor_id: options[:actor_id]}), (email_template[:notification_type] if email_template.present?), { actor_id: options[:actor_id] })
			else
				employee_onboarding_notifications.each do |actor_id, notification_type|
					update_reminder_schedule(reminder_needed?(self, false, { actor_id: actor_id }), notification_type, { actor_id: actor_id })
				end
			end
		else
			update_reminder_schedule(reminder_needed?(self), Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE[demodulize(self)])
		end
	end

	def update_reminder_schedule(remind, notification_type, options = {})
		mod = self.is_a?(Itil::Ticket) ? self.ticket : self
		remind ? schedule_approval_reminder(mod, notification_type, options) : remove_approval_reminder(mod, notification_type, options)
	end

	def schedule_approval_args(mod, schedule_time, team, options = {})
		webhook_url = "https://#{TaskSchedulerConfig["domain"]}/scheduled_task/approval_reminder?auth_key=#{generate_jwt_token}"
		module_type = Itil::EmailNotificationConstants::REMINDER_MODULES_BY_ID.key(demodulize(mod))
		payload = {	'account_id' => mod.account.id,'module_id' => mod.id, 'module_type' => module_type }
		payload['actor_id'] = options[:actor_id] if options[:actor_id].present?
	 	{method: :schedule_task, job_id: get_job_id(mod.id, module_type, team, options), payload: payload, webhook_url: webhook_url, schedule_time: schedule_time.utc.iso8601}
 	end

	def get_reminder_interval(notification_type, workspace)
		context = workspace || Account.current
		email_notification = context.email_notifications.find_by(notification_type: notification_type)
		(email_notification ? email_notification.options || {} : {} )["reminder"]
		# (email_notification.options || {})['reminder']
	end

	def reminder_needed?(mod, remind = false, options = {})
		(remind || is_ticket_or_change?(mod) || post_incident_report?(mod)) ? check_module_status(mod) : onboarding_or_offboarding?(mod) ? (mod.status != FormService::EmpOnboardingConstants::STATUS[:cancelled] && !mod.form_filled?(options[:actor_id])) : mod.notifiable?
	end

	def is_ticket_or_change?(mod)
		[:ticket, :change].include?(demodulize(mod))
	end

	def onboarding_or_offboarding?(mod)
		[:onboardingrequest, :offboardingrequest].include? demodulize(mod)
	end

	def post_incident_report?(mod)
		demodulize(mod) == :postincidentreport
	end

	def journey_request_approval?(mod)
		demodulize(mod) == :journeyrequestactivity
	end

	def demodulize(mod)
		mod.class.name.demodulize.downcase.to_sym
	end

	private

	def generate_jwt_token
		JWT.encode({}, TaskSchedulerConfig["callback_secret"], 'HS256')
	end

	def check_module_status(mod)
		mod.approval_requested? && ( (mod.is_a?(Itil::Change) || mod.is_a?(Helpdesk::PostIncidentReport)) ? true : !mod.spam? )
	end

	def reminder_workspace_for(mod)
		case mod
		when JourneyRequestActivity
			mod.try(:notification_workspace)
		else
			mod.try(:workspace)
		end
	end

	def schedule_approval_reminder(mod, notification_type, options = {})
		interval = get_reminder_interval(notification_type, reminder_workspace_for(mod))

		Rails.logger.info("schedule_approval_reminder for #{demodulize(mod)}, interval: #{interval}")
		SidekiqWorker.enqueue(Scheduler::ApprovalReminder, schedule_approval_args(mod, interval.to_i.hours.from_now, "ap_rem".freeze, options)) if interval
	end

	def remove_approval_reminder(mod, notification_type, options = {})
		SidekiqWorker.enqueue(Scheduler::ApprovalReminder, delete_approval_args(mod, "ap_rem".freeze, options)) if get_reminder_interval(notification_type, reminder_workspace_for(mod))
	end

	def delete_approval_args(mod, team, options = {})
		module_type = Itil::EmailNotificationConstants::REMINDER_MODULES_BY_ID.key(demodulize(mod))
		{ method: :delete_task, job_id: get_job_id(mod.id, module_type, team, options) }
	end

	def get_job_id(mod_id, mod_type, team, options = {})
		if options[:actor_id].present?
			TaskSchedulerConfig["job_id"][team] + "#{Account.current.id}_#{mod_type}_#{mod_id}_#{options[:actor_id]}"
		else
			TaskSchedulerConfig["job_id"][team] + "#{Account.current.id}_#{mod_type}_#{mod_id}"
		end
	end
end
