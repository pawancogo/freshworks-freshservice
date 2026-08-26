class Integrations::FetchYammerPosts < BaseWorker
		sidekiq_options queue: :yammerWorker
			def perform(args)
				Sharding.run_on_all_replicas do
					result_set = ActiveRecord::Base.connection.select_all('select installed_applications.id,installed_applications.account_id from installed_applications 
						join accounts on accounts.id = installed_applications.account_id 
						join subscriptions on subscriptions.account_id = accounts.id and subscriptions.state != "suspended" and subscriptions.subscription_plan_id != 1 
						join applications on applications.id = installed_applications.application_id and applications.name = "yammer"')
					if result_set.length > 0
						result_set.each do |res| 
							SidekiqWorker.enqueue(Integrations::YammerFeedWorker, {:installed_app_id => res["id"], :account_id => res["account_id"], :action => true})
						end
					end
      			end
			end
end