class Integrations::PagerdutyWorker < BaseWorker

	sidekiq_options queue: :integrationbg_Worker
	include Itil::Integrations::PagerdutyUpdates
	def perform(args)
		act_obj = Object.const_get(args[:act_on_class]).find(args[:act_on_id])
		send("#{args[:event]}_to_pagerduty",{:act_on => act_obj, :args => args})
	end
end