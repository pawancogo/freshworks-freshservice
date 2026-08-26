class ClearFreshPipe < BaseWorker
	
	sidekiq_options queue: :to_fresh_pipe

	def perform(args)
		return if FreshpipeServices::ServiceHandler.open?(:central_service)
		FreshpipeServices::PushToCentral.poll_sqs
	end
end