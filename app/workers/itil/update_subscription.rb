class Itil::UpdateSubscription < BaseWorker

  include Redis::OthersRedis

  sidekiq_options queue: :update_subscription

  def perform(args)
    around_admin_shard_of(args[:account_id]) do |account|
      if args[:state_changes].present?
        if args[:state_changes].include? "suspended"
          if args[:state_changes].first == "suspended"
            # Account is reactivated
            # unblocking the custom mailboxes from email platform on account reactivation
            SidekiqWorker.enqueue(SuspendUnblockMailboxes, {action: 'unblock'})
            # Enable AMS and OCS
            Ams::AccountUpdater.global_enqueue(account_id: account.id, state: true) if Ams.enabled_in_current_account?
            # subscription cache will not be always updated here.
            (account.subscription.active? ? Ocs::Worker::UpdateAccount.update_status(account.id, 'ACTIVE') : Ocs::Worker::UpdateAccount.update_status(account.id, 'TRIAL')) if account.oncall_scheduling_enabled?
          else
            # Account is suspended
            # suspending the custom mailboxes from email platform on account suspension
            SidekiqWorker.enqueue(SuspendUnblockMailboxes, {action: 'suspend'})
            # Disable AMS and OCS
            Ams::AccountUpdater.global_enqueue(account_id: account.id, state: false) if Ams.enabled_in_current_account?
            Ocs::Worker::UpdateAccount.update_status(account.id, 'INACTIVE') if account.oncall_scheduling_enabled?
          end
        end
        Ocs::Worker::UpdateAccount.update_status(account.id, 'ACTIVE') if args[:state_changes].first == 'trial' && args[:state_changes].second == 'active'
      end
      if args[:reset_portal_cache?]
        account.incr_portal_cache_version
      end
    end
  end
end
