class Itil::ItilSubscription < ApplicationRecord
  include Itil::RedisKeys
  include Redis::OthersRedis
  include Cmdb::CmdbConstants
  include Asset::Cache::CiType
  include ::ModelUtilitiesConcerns::ValidationErrors

  class Subscription::AssetLimitError < StandardError ; end

	self.table_name = "itil_subscriptions"

  MAX_MANAGED_ASSETS_LIMIT = 1000000 # Having 1 million as managed assets count high cap for trial and unlimited assets plan accounts
  
  belongs_to_account
  belongs_to :subscription

  validates_numericality_of :free_assets, :only_integer => true
  validates_numericality_of :asset_limit, :only_integer => true, :allow_nil => true

  after_update :change_requester_limit_key, if: :saved_change_to_requester_limit?

  def asset_limit_reached?
    return false if !Account.current.itam_asset_pricing_v2? && Account.current.itam_advanced?
    managed_assets_count = managed_assets_count_from_redis.to_i
    subscribed_assets_limit = ((subscription.trial? || subscription.unlimited_asset_plan?) ? MAX_MANAGED_ASSETS_LIMIT : asset_limit.to_i)
    managed_assets_count >= subscribed_assets_limit
  end

  def set_asset_count(incr = true, value = nil)
    assets_limit = (subscription.unlimited_asset_plan? || subscription.trial?) ? MAX_MANAGED_ASSETS_LIMIT : asset_limit
    if Account.current.itam_asset_pricing_v2?
      return true if Asset::RedisManagedAssetsCount.compute_v2(incr, assets_limit, value)
    else
      return true if Asset::RedisManagedAssetsCount.compute(incr, assets_limit)
    end
    raise Subscription::AssetLimitError
  end

  def total_assets(old_subscription = nil)
    return nil if subscription.unlimited_asset_plan? # should not be consumed anywhere for limit checks
    db_count = total_managed_assets
    return db_count if old_subscription.present? && !old_subscription.active? && subscription.active?
    max_assets_limit = subscription.trial? ? MAX_MANAGED_ASSETS_LIMIT : asset_limit.to_i
    return db_count if db_count <= max_assets_limit
    redis_key = TOTAL_ASSETS % { account_id: account_id }
    Rails.logger.tagged("RedisManagedAssetsCount") { Rails.logger.error "DB count breached asset limit for account: #{ account.id }, limit: #{ max_assets_limit }, DB count: #{ db_count }, Redis value: #{ get_others_redis_key(redis_key) }" }
    set_total_assets(redis_key) # resync DB and Redis count
    max_assets_limit # to avoid auto subscription of addtional packs due to inconsistency issue
  end

  # Retrieval from DB, incase the total assets from redis is not available
  def total_managed_assets
    Sharding.run_on_replica do
      if Account.current.itam_asset_pricing_v2?
        managed_assets_by_pricing_v2
      else
        return 0 if Account.current.itam_advanced? # calculation logic to find customers on advanced itam with pricing v1
        account.config_items.active.joins(source_mappings: :config_item_source).where(source_condition).uniq.count
      end
    end 
  end

  def managed_assets_by_pricing_v2
    begin
      @s3_subtree_ids = Cmdb::CiType.aws_s3_bucket.subtree_ids
      if Account.current.itam_advanced?
        non_s3_without_d42_source_count + (s3_without_d42_source_count / 10.to_f)
      else
        count_without_s3 = account.config_items.active.where(non_s3_assets_condition).count
        s3_count = account.config_items.active.where(s3_assets_condition).count / 10.to_f
        count_without_s3 + s3_count
      end
    rescue ActiveRecord::RecordNotFound
      Rails.logger.error("Exception occured while fetching cmdb ci_tyes data from AWS S3 Bucket")
      return 0
    end
  end

  def source_condition
    # existing assets condition by pricing v1
    ['cmdb_config_items.roots_ref_id = ? AND cmdb_config_items.is_discovery_enabled = ? AND cmdb_config_items.ci_type_id NOT IN (?) AND itil_field_choices.value IN (?)', CI_TYPES[:hardware], true, excluded_ci_type_cache(account_id), Cmdb::CmdbHelper::MANAGED_ASSET_AUTHORS_LABEL]
  end

  def non_s3_without_d42_source_count
    sql = ActiveRecord::Base.send(:sanitize_sql_array, ['select A.id from cmdb_config_items A where A.account_id = ? and A.deleted = 0 and A.disabled = 0 and A.ci_type_id NOT IN (?) AND NOT EXISTS (select 1 from cmdb_source_mappings B join itil_field_choices C on C.account_id = ? and C.field_type = ? and C.choice_id = B.source_id and C.value = ? where B.account_id = ? and B.item_type = ? and B.item_id = A.id);',
                                                  Account.current.id, @s3_subtree_ids, Account.current.id, Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source], Cmdb::CmdbHelper::DEVICE42_AUTHOR_LABEL, Account.current.id, Cmdb::SourceMapping::ITEM_TYPES[:config_item]])
    ActiveRecord::Base.connection.execute(sql).count
  end

  def s3_without_d42_source_count
    sql = ActiveRecord::Base.send(:sanitize_sql_array, ['select A.id from cmdb_config_items A where A.account_id = ? and A.deleted = 0 and A.disabled = 0 and A.ci_type_id IN (?) AND NOT EXISTS (select 1 from cmdb_source_mappings B join itil_field_choices C on C.account_id = ? and C.field_type = ? and C.choice_id = B.source_id and C.value = ? where B.account_id = ? and B.item_type = ? and B.item_id = A.id);',
                                                        Account.current.id, @s3_subtree_ids, Account.current.id, Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source], Cmdb::CmdbHelper::DEVICE42_AUTHOR_LABEL, Account.current.id, Cmdb::SourceMapping::ITEM_TYPES[:config_item]])
    ActiveRecord::Base.connection.execute(sql).count
  end

  def non_s3_assets_condition
    # calculation logic to find assets except s3 on basic with pricing v2
    ActiveRecord::Base.send(:sanitize_sql_array, ['cmdb_config_items.ci_type_id NOT IN (?)', @s3_subtree_ids])
  end

  def s3_assets_condition
    # calculation logic to find s3 assets on basic itam with pricing v2
    ActiveRecord::Base.send(:sanitize_sql_array, ['cmdb_config_items.ci_type_id IN (?)', @s3_subtree_ids])
  end

  private

    def set_total_assets(redis_key)
      value = total_managed_assets
      set_others_redis_key(redis_key, value, false)
      value
    end

    def change_requester_limit_key
      redis_key = REQUESTER_LIMIT_REACHED % {:account_id => self.account_id}
      redis_key_val = get_others_redis_key(redis_key)
      requesters_count = account.contacts.count
      remove_others_redis_key redis_key if(redis_key_val && (requester_limit.nil? || (requester_limit.to_i > requesters_count)))
      $redis_others.set(redis_key,requesters_count) if(!requester_limit.nil? && (requester_limit.to_i - 10) <= requesters_count) 
    end

    def managed_assets_count_from_redis
      # used by config item callbacks via discovery
      redis_key = TOTAL_ASSETS % { account_id: account_id }
      redis_key_val = get_others_redis_key(redis_key)
      return redis_key_val if redis_key_val
      set_total_assets(redis_key)
    end
end
