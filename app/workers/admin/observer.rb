module Admin::Observer

	class BaseObserverWorker < BaseWorker
		
		sidekiq_options queue: :observer

		attr_accessor :account

		def perform args
			newrelic_block_with_ensure(args, -> { Thread.current[:observer_doer_id] = nil }) do
				self.account = Account.current
				doer = self.account.users.find(args[:doer_id])
				evaluate_on = module_scoper.find(args[:module_id])
				current_events = args[:current_events].symbolize_keys
				Thread.current[:observer_doer_id] = doer.id
				Rails.logger.debug "Starting observer_worker for evaluate_on #{evaluate_on.id}, doer #{doer.id}, event #{current_events.inspect}"
				execute_rules(doer, evaluate_on, current_events)
			end
		end

		def execute_rules(doer, evaluate_on, current_events)
			rules_matched = false
			rules_scoper.each do |vr|
				is_a_match = vr.check_events doer, evaluate_on, current_events
				rules_matched = true if is_a_match
			end
			evaluate_on.save if rules_matched
		end
	end

	class TicketWorker < BaseObserverWorker
		def module_scoper
			self.account.tickets
		end

		def rules_scoper
			self.account.observer_rules_from_cache
		end
	end

	class TicketWorkerEngine < TicketWorker
		sidekiq_options queue: :observer_engine
	end


	class ChangeWorker < BaseObserverWorker
		def module_scoper
			self.account.itil_changes
		end

		def rules_scoper
			self.account.change_observer_rules_from_cache
		end
	end

	class ProblemWorker < BaseObserverWorker
		def module_scoper
			self.account.problems
		end

		def rules_scoper
			self.account.problem_observer_rules_from_cache
		end
	end

	class ReleaseWorker < BaseObserverWorker
		def module_scoper
			self.account.releases
		end

		def rules_scoper
			self.account.release_observer_rules_from_cache
		end
	end	

	class ChangeWorkerEngine < ChangeWorker
		sidekiq_options queue: :observer_engine
	end

	class ProblemWorkerEngine < ProblemWorker
		sidekiq_options queue: :observer_engine
	end

	class ReleaseWorkerEngine < ReleaseWorker
		sidekiq_options queue: :observer_engine
	end	
end