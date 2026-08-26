# frozen_string_literal: true

# any mailer method that handles deliver_custom by itself should be a self method on the mailer class
# other methods, can remain instance methods.
# eg - https://github.com/freshdesk/itildesk/blob/master/app/mailers/sla_notifier.rb#L37
class ApplicationMailer < ActionMailer::Base

	before_action :block_spam_accounts

	private

	def block_spam_accounts
		# ActionMailer aborts processing if response_body is set in a callback hook
		# This behavior comes from AbstractController::Callbacks 
		# https://github.com/rails/rails/blob/4-2-stable/actionpack/lib/abstract_controller/callbacks.rb#L12
		self.response_body= "Abort!" if Account.current&.spam_email?
	end

	def portal_or_account_url
		portal_or_account.full_url
	end

	def portal_or_account_name
		portal_or_account.portal_name
	end

	def portal_or_account
		Portal.current || Account.current
	end

	def set_email_config(email_config = Account.current.primary_email_config)
		ActionMailer::Base.set_email_config(email_config)
	end

	# can instrument notifications for logging
	# def halted_callback_hook(filter)
	# 	ActiveSupport::Notifications.instrument("halted_callback.action_mailer", :filter => filter)
	# end
end

# ActiveSupport::Notifications.subscribe('halted_callback.action_mailer') do |name, start, finish, id, payload|
# 	Rails.logger.info name, start, finish, id, payload
# end