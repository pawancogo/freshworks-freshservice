class DelegateDeletion < BaseWorker

		sidekiq_options queue: :delegate
		
		def perform(args)
			args.symbolize_keys!
			expired_delegate = Account.current.delegations.find_by(id: args[:delegate_id])
			expired_delegate.destroy
		end
end