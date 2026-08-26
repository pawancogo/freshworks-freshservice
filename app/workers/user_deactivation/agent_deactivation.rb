# frozen_string_literal: true

class UserDeactivation::AgentDeactivation < BaseWorker

	sidekiq_options queue: :scripts, retry: 1

	def perform(args)
		set_current_user args
		service_obj = ServiceObjects::User::AgentDeactivation.new(args)
		service_obj.execute_deactivation_process
	end

end