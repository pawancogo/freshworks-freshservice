class Integrations::YammerFeedWorker < BaseWorker

	sidekiq_options queue: :yammerWorker
	def perform(args)
		Integrations::SyncYammer.new(args)
	end
end