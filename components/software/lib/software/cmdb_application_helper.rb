# frozen_string_literal: true
module Software::CmdbApplicationHelper
  private

  def metric_cards(meta_hash, is_discovered_view = false)
    # status wise applications count
    Cmdb::Application::STATUS_CODES.each { |_id, status| meta_hash[status] = 0 }
    Account.current.cmdb_applications.permissible(User.current).select('status_id, count(*) as cnt').group(:status_id).each do |record|
      meta_hash[Cmdb::Application::STATUS_CODES[record.status_id] || :discovered] += record.cnt
    end
    return if is_discovered_view
    saas_cost_insights = BaseRedis.get_full_hash(Redis::RedisKeys.key(:saas_cost_insights, Account.current.id))
    meta_hash[:current_spend] = saas_cost_insights['current_spend']
    meta_hash[:potential_savings] = saas_cost_insights['potential_savings']
  end

  def discovered_with_publisher
    total_apps = Account.current.cmdb_applications.permissible(User.current).where(status_id: [Cmdb::Application::STATUS_KEYS_BY_LABELS[:discovered], nil]).where.not(manufacturer_id: nil).count
    total_apps
  end

  def apps_and_users_count
    app_count = fetch_saas_app_count
    key = MemcacheKeys::SOFTWARE_SAAS_USER_COUNT % { account_id: Account.current.id, user_id: User.current.id }
    user_count = (MemcacheKeys.fetch(key, 10.minutes.to_i) do
      fetch_saas_app_user_count
    end)
    { total_apps: app_count, total_users: user_count }
  end

  def fetch_saas_app_count
    Sharding.run_on_replica { Account.current.cmdb_applications.permissible(User.current).where(application_type: Cmdb::Application::APP_TYPES.key(:saas)).count }
  end

  def fetch_saas_app_user_count
    Sharding.run_on_replica { Account.current.cmdb_applications.permissible(User.current).joins(:application_users).where({application_type: Cmdb::Application::APP_TYPES.key(:saas), 'cmdb_application_users.staleness' => false}).select('COUNT(DISTINCT cmdb_application_users.user_id) AS total_user_count')[0].total_user_count }
  end
end
