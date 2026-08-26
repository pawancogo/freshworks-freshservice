class ClearAccountData  < BaseWorker
	sidekiq_options queue: :purge_data

	include FreshdeskCore::Model
	include Account::PayloadHelper

	def perform(args)
		around_admin_shard_of(args[:account_id]) do |account|
			deleted_customer = DeletedCustomers.find_by(account_id: account.id)
			if subscription_cancel_complete(account)
				update_status(deleted_customer, STATUS[:in_progress])
				begin
					send_account_destroy_payload(account)
					perform_destroy(account)
				rescue Exception => error
					update_status(deleted_customer, STATUS[:failed])
					CustomMailer.post(
						to: Helpdesk::EMAIL[:fsdevopsemail],
						cc: '',
						subject: "ClearAccountData: Account deletion failed for account #{account.id} on #{PodConfig['CURRENT_POD']}",
						content: "Account deletion failed.\n\nAccount ID: #{account.id}\nDomain: #{account.full_domain}\nPod: #{PodConfig['CURRENT_POD']}\nJob ID: #{jid}\n\nError: #{error.message}\n\nStacktrace:\n#{error.backtrace.join("\n")}"
					).deliver_custom
					Rails.logger.tagged("ACCOUNT_DELETION_FAILURE") { Rails.logger.error("Error occurred while deleting account: #{args[:account_id]} JobID: #{jid} ErrorMessage: #{error.message}") }
					NewRelic::Agent.notice_error(error, { description: "Account deletion failed. Account ID: #{account.id} Job ID: #{jid}" })
				end

				update_status(deleted_customer, STATUS[:deleted])
			else
				deleted_customer.try(:destroy)
				account.remove_account_cancel_revertible_key
			end
		end
	end

	private

	def update_status(deleted_customer, status)
		deleted_customer.update(:status => status) if deleted_customer
	end

	def subscription_cancel_complete(account)
		return true if account.subscription_from_cache.suspended?
		subscription_cancel?
	end

  def subscription_cancel?
		response = Billing::Service::SubscriptionService.retrieve_subscription
		return false unless response
		response.dig('subscription', 'status') == 'cancelled'
	end
end
