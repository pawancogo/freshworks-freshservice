class PurgeSuspendedAccounts < BaseWorker
	
	sidekiq_options queue: :purge_data
	
	def perform(args)
		# accounts with subscriptions updated before "suspended_time" that are in "suspended" state
		default_days = (BaseRedis.get_key(:purge_suspended_accounts_cool_off_period) || 7).to_i.days.ago if Rails.env.staging?
		suspended_time = default_days || 90.days.ago
		index = 0 #used to spread out 200 jobs every one hour.
		Sharding.run_on_all_replicas do
			Subscription.current_pod.where(["subscriptions.cancelled_at <= ? and subscriptions.state = 'suspended'",
				suspended_time]).select(["id, account_id"]).find_in_batches(batch_size: 50) do |subscriptions|
					index += 1
					enqueue_time = index.hour.from_now
					subscriptions.each do |subscription|
						begin
							subscription.account.make_current
							next if subscription.account.cloned_account?
							if subscription.account.is_sandbox?
								subscription.account.workspaces.each do |ws|
									ws_display_id = ws.display_id
									kairos_jb_id = "#{subscription.account.prod_account_id}_#{ws_display_id}"
									if subscription.account.ws_prod?(ws)
										args = {method: "enque_job".freeze, id: kairos_jb_id, scheduled_time: enqueue_time.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: subscription.account.prod_account_id, sandbox_account_id: subscription.account.id, workspace_id: ws_display_id, to_invoke: 'sandbox_destroy'}}
										SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
									end
								end
							else
								GlobalSidekiqWorker.enqueue_at(enqueue_time, ClearAccountData, {:account_id => subscription.account_id})
							end
						rescue Exception => e 
							NewRelic::Agent.notice_error(e,{:description =>"Stale subscription entry : #{subscription.inspect} Error Message - #{e.message}"}) 
							Rails.logger.error("Error while schedule job for account deletion #{subscription.account_id} : #{subscription.inspect} Error Message - #{e.message}")
						ensure
							Account.reset_current_account
						end
					end
			end
		end
		MigrationTemplates.process("job_for_all_shards", {klass: "PurgeDraftAttachments", set_queue: :purge_draft_attachment, retry: 3, raise_exception: true})
	end
end
