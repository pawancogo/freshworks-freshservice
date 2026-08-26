module MailObserver

	def self.delivered_email(mail)
		logger = ActionMailer::Base.logger
		logger.tagged(mail.message_id) do
			logger.info do
				recipients = Array(mail.to).join(', ')
				"Sent mail to #{recipients}"
			end
		end
		logger.debug { mail.encoded }
	end
end