# frozen_string_literal: true
class Workers::PurchaseOrderReminder < BaseWorker
  sidekiq_options queue: :purchase_order_notification

  def perform(params)
    newrelic_begin_rescue do
      account_id = params[:account_id]
      Sharding.select_shard_of(account_id) do
        Account.fetch_by_id(account_id).make_current
        purchase_order = Pom::PurchaseOrder.find(params[:id])
        purchase_order.remind!
      end
    end
  end
end
