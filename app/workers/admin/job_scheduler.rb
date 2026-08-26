class Admin::JobScheduler < BaseWorker

	sidekiq_options queue: :job_scheduler

	attr_accessor :subscription_type
	attr_reader :args

	def perform(args)
		@subscription_type = args[:subscription_type].to_sym
		@args = args
		(args[:account_iterator] ||= {})[:select] = 'accounts.id'
		args[:account_iterator][:batch_size] ||= 250
		populate_account_iterator_options(args[:account_iterator])
		if empty_queue?(task[:queue_name])
			class_name = task[:class_name]
			Sharding.run_on_all_replicas do
				# RecurringJobsStatus - ensuring that not more than 1 job is enqueued/running for an given account/workspace
				AccountIterator.each(args[:account_iterator]) do |account|
					if ws_specific_enqueue?(account)
						ws_scoper(account).each do |workspace|
							next if RecurringJobsStatus.can_skip_job_enqueue?(account_id: account.id, workspace_id: workspace.display_id, job_type: job_type, job_id: jid) rescue false
							SidekiqWorker.enqueue(class_name, { account_id: account.id, workspace_id: workspace.display_id, parent_jid: jid }.merge(worker_args))
						end
					elsif condition?(account)
						next if RecurringJobsStatus.can_skip_job_enqueue?(account_id: account.id, job_type: job_type, job_id: jid) rescue false
						SidekiqWorker.enqueue(class_name, {account_id: account.id, parent_jid: jid}.merge(worker_args))
					end
				end
			end
		end
	end

	private

		def task
			tasks[subscription_type]
		end

		def condition? account
			true
		end

		def ws_specific_enqueue?(account)
			false
		end

		def worker_args
			{}
		end

		def populate_account_iterator_options(_options)
		end

		def ws_scoper(account)
			account.workspaces.visible
		end
end
