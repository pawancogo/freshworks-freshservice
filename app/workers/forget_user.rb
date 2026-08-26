class ForgetUser < BaseWorker
	sidekiq_options queue: :forget_user

	def perform(args)
		user = Account.current.all_contacts.find(args[:user_id])
		options = args[:options] && args[:options].symbolize_keys
		service_object = ServiceObjects::User::Forget.new(user, options)
		service_object.hard_forget!
	end
end
