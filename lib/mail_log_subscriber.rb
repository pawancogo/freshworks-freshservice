module MailLogSubscriber

	def deliver(event)
		# no-op
	end
end

ActionMailer::LogSubscriber.prepend(MailLogSubscriber)