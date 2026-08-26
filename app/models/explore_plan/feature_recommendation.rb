# frozen_string_literal: true

class ExplorePlan::FeatureRecommendation
  def initialize(account: Account.current)
    @account = account
  end

  def all
    JSON.parse(BaseRedis.get_key(account_redis_key)) rescue nil
  end

  def most_recommended
    ExplorePlan::MostRecommended.new(feature_recommendation: self).call
  end

  def recommended_features(goal: nil)
    ExplorePlan::RecommendedFeature.new(feature_recommendation: self, goal: goal).call
  end

  def map_to(account_id)
    return if Rails.env.production?
    BaseRedis.set_key(staging_mapped_key, account_id)
  end

  def mapped_to
    BaseRedis.get_key(staging_mapped_key) || @account.id
  end

  def unset_mapped_to
    BaseRedis.del(staging_mapped_key)
  end

  private

  def staging_mapped_key
    Redis::RedisKeys::EXPLORE_PLAN_ACCOUNT_MAP % {account_id: @account.id}
  end

  def account_redis_key
    key = Rails.env.production? ? @account.id : mapped_to
    Redis::RedisKeys::EXPLORE_PLAN_FEATURE_RECOMMENDATIONS % { account_id: key }
  end
end
