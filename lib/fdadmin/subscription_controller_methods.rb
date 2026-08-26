module Fdadmin::SubscriptionControllerMethods

  def fetch_subscription_details(subscription)
    return { not_found: true } unless subscription
    subscription_hash = {}
    subscription_hash[:account_id] = subscription.account_id
    subscription_hash[:state] = subscription.state
    subscription_hash[:amount] = subscription.amount
    subscription_hash[:next_renewal_at] = subscription.next_renewal_at
    subscription_hash[:created_at] = subscription.created_at
    subscription_hash[:currency_name] = subscription.currency_name
    subscription_hash[:account_name] = subscription.account.name
    subscription_hash
  end

  def search(search)
    return [] unless search
    DomainMapping.joins('INNER JOIN shard_mappings ON shard_mappings.account_id = domain_mappings.account_id').where(['domain LIKE ?', "%#{search}%"]).limit(30).select(:account_id, :domain, :'shard_mappings.shard_name', :'shard_mappings.pod_info')
  end

end
