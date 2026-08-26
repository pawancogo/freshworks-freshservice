class CmdbFeature < Features::Feature

  include Itil::OthersRedis
  include Reports::Freshvisuals::ConfigPublisher
  include ::UtilityConcerns::CentralService

  validate :validate_managed_assets_update, :on => :create # do not add feature when Asset::UpdateManagedAssets Worker is in progress
  after_commit :seed_data
  after_destroy :remove_data

  central_publishable central_target: :feature, blueprint: FeatureBlueprint, on: [ :create ]

  def trigger_post_signup_callbacks
    push_to_central
    push_to_central_v2
  end

  private

  def validate_managed_assets_update
    return if self.account.new_signup?
    redis_key = Itil::RedisKeys::FEATURE_DATA_DISABLE % {:account_id => self.account.id}
    self.errors.add(:base, I18n.t('cmdb.scheduled_update_inprogress')) and return false if exists?(redis_key)
  end

  def remove_data
    begin
      acc = self.account
      update_managed_assets(acc) if acc.subscription_from_cache.non_asset_plan?
      acc.set_data_drop_key(:feature) #feature_data_drop is cmdb redis key name
    rescue => e 
      NewRelic::Agent.notice_error(e, description: "Error occurred while removing data for CmdbFeature with
        ACCOUNT ID = #{self.account.id}")
    end
  end
  
  def update_managed_assets(account)
    account.probes.update_all({:active => 0}) 
    condition = Account.current.itam_asset_pricing_v2? ? '' : ["author_type IN (?) or author_id=?", [Cmdb::CmdbHelper::PROBE_AUTHOR, Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR], account.system_user_from_cache.id] # existing bug for older customers - to be changed to source
    item_arr = account.config_items.active.where(condition).pluck(:id)
    return unless item_arr.any?
    account.config_items.active.where(condition).update_all(disabled: true)
    s_plan = account.subscription_from_cache
    redis_key = Itil::RedisKeys::TOTAL_ASSETS % {:account_id => account.id}
    remove_others_redis_key(redis_key)
    redis_set_key = Redis::RedisKeys.key(:managed_asset_transactions, Account.current.id)
    remove_others_redis_key(redis_set_key)
    redis_key = Itil::RedisKeys::FEATURE_DATA_DISABLE % {:account_id => account.id}
    set_others_redis_key(redis_key, 1, false)
    SidekiqWorker.enqueue(Asset::UpdateManagedAssets,{ :acc_id => account.id, :item_arr => item_arr })
  end

  def seed_data
    push_to_central
    return true if self.account.new_signup?
    redis_key = Itil::RedisKeys::FEATURE_DATA_DROP                                  
    if sorted_key_exists(redis_key, self.account.id)
      remove_others_sorted_key(redis_key, self.account.id) 
      self.account.probes.update_all({:active => 1}) 
      return
    end
    self.account.make_current unless self.account == Account.current
    filter = Itil::FeatureConstants::FS_FIXTURES.select {|f| f =~ /^#{(Itil::FeatureConstants::ASSETS_FIXTURE).join('_|')}_/ }
    filter.delete('917_sam.rb')
    SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, filter)
  end

  def push_to_central
    sync_params = { account_id: Account.current.id, model: :application_static_property, pipeline: 'central', meta: 'analytics' }
    job_id = SidekiqWorker.enqueue_at(2.minutes.from_now, Central::SyncWorker, sync_params)
    Rails.logger.info("Enqueue application static data central push  for account: #{Account.current.id}, job_id: [#{job_id}], params: [#{sync_params}]")
  end
end
