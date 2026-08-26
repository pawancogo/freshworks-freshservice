# frozen_string_literal: true
class ProcessPurgeAssetCandidates < BaseWorker
  sidekiq_options queue: :destroy_cmdb, retry: 1

  def perform(args)
    Sharding.run_on_all_replicas do
      AccountIterator.each(batch_size: 200, joins: :subscription, conditions: "subscriptions.state = 'active' OR subscriptions.state = 'trial'") do |account|
        next if account.is_sandbox? || !account.has_features?(%i[alert_management service_awareness])
        SidekiqWorker.enqueue(PurgeAssetCandidateWorker, account_id: account.id)
      end
    end
  end
end
