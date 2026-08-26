# frozen_string_literal: true
module Helpdesk::ApiMethods
  API_LIMIT = 1000

  def get_redis_key(key)
    newrelic_begin_rescue { $rate_limit.get(key) }
  end

  def get_redis_hash_key(key)
    BaseRedis::RateLimit.get_full_hash(key)
  end

  def plan_api_limit
    plan_api_limit_key = Redis::RedisKeys.key(:plan_api_limit, Account.current.subscription_from_cache.subscription_plan_id)
    MemoizeUntil.add_to(:day, plan_api_limit_key)
    MemoizeUntil.day(plan_api_limit_key) do
      $rate_limit.get(plan_api_limit_key).to_i
    end
  end

  def account_api_limit
    get_redis_key(Redis::RedisKeys.key(:account_api_limit, Account.current.id))
  end

  def api_min_limit
    account_api_min_limit || plan_api_min_limit || default_api_min_limit
  end

  def default_api_limit
    MemoizeUntil.day(:api_v2_limit) do
      get_redis_key(Redis::RedisKeys::DEFAULT_API_LIMIT)
    end
  end

  def api_limit
    (account_api_limit || plan_api_limit || default_api_limit || API_LIMIT).to_i
  end

  def account_api_min_limit
    limit_hash = get_redis_hash_key(Redis::RedisKeys.key(:account_api_min_limit, Account.current.id))
    return nil if limit_hash.blank?

    api_min_limit_hash(limit_hash)
  end

  def plan_api_min_limit
    plan_id = Account.current.subscription_from_cache.subscription_plan_id

    limit_hash = get_redis_hash_key(Redis::RedisKeys.key(:plan_api_min_limit, plan_id))
    return nil if limit_hash.blank?

    api_min_limit_hash(limit_hash)
  end

  def default_api_min_limit
    # Setting sprout limit as default limit
    default_path_limit = SubscriptionPlan::PLAN_MIN_API_LIMITS.first.last
    api_min_limit_hash(default_path_limit)
  end

  def set_addon_api_limit(action, quantity)
    acc_key_name = Redis::RedisKeys.key(:account_api_min_limit, Account.current.id)
    if action == :removal
      BaseRedis::RateLimit.remove_key acc_key_name
    else
      lim_hash = SubscriptionPlan::ADDON_API_PACK_LIMITS.stringify_keys[quantity.to_s]
      lim_hash.each do |lim|
        BaseRedis::RateLimit.add_to_hash acc_key_name, lim.first, lim.last
      end
    end
  end

  private

   def api_min_limit_hash(path_limit)
    path_limit.symbolize_keys!
    {
      total: path_limit[:overall_limit].to_i,
      granularity: "MINUTE",
      paths: [
        {method: "GET", path_verbs: [{verb_type: "EXACT", value: "/api/v2/agents"}], limit: path_limit[:agent_list].to_i, granularity: "MINUTE"},
        {method: "GET", path_verbs: [{verb_type: "EXACT", value: "/api/v2/requesters"}], limit: path_limit[:contact_list].to_i, granularity: "MINUTE"},
        {method: "POST", path_verbs: [{verb_type: "EXACT", value: "/api/v2/tickets"}], limit: path_limit[:ticket_create].to_i, granularity: "MINUTE"},
        {method: "GET", path_verbs: [{verb_type: "EXACT", value: "/api/v2/tickets"}], limit: path_limit[:ticket_list].to_i, granularity: "MINUTE"},
        {method: "GET", path_verbs: [{verb_type: "STARTS_WITH", value: "/api/v2/tickets"}], limit: path_limit[:ticket_show].to_i, granularity: "MINUTE"},
        {method: "PUT", path_verbs: [{verb_type: "STARTS_WITH", value: "/api/v2/tickets"}], limit: path_limit[:ticket_update].to_i, granularity: "MINUTE"},
        {method: "GET", path_verbs: [{verb_type: "EXACT", value: "/api/v2/assets"}], limit: path_limit[:asset_list].to_i, granularity: "MINUTE"},
        {method: "PUT", path_verbs: [{verb_type: "STARTS_WITH", value: "/api/v2/assets"}], limit: path_limit[:asset_update].to_i, granularity: "MINUTE"},
        {method: "ANY", path_verbs: [{verb_type: "STARTS_WITH", value: "/api/v2/itam"}], limit: path_limit[:itam_limit].to_i, granularity: "MINUTE"}
      ]
    }
   end
end
