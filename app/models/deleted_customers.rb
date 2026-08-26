class DeletedCustomers < ApplicationRecord

  self.primary_key = :id
	serialize   :account_info
	validates_uniqueness_of :account_id


  def reactivate
    event = SubscriptionEvent.deleted_event(account_id)
    event.delete if event
    is_deleted = GlobalSidekiqWorker.remove_delayed do |klass, account|
      account == self.account_id && klass.eql?("ClearAccountData")
    end
    delete and return if is_deleted[0]

    args = {method: "deque_job".freeze, id: account_id, partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: account_id , to_invoke: 'clear_account_data'}}
    response = KairosWrapper.deque_job(args.deep_symbolize_keys)
    delete if response.code == 200
  end

  def remove_customer
    delete
  end
end
