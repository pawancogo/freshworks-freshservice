# frozen_string_literal: true

module FeatureRecommendationsTestHelper
  def sample_master_list
    {'features' =>
      [
        {'value' => 0, 'percentile_benchmarks' => {'25' => 4, '50' => 11}, 'name' => 'canned_responses' },
        {'value' => 3, 'percentile_benchmarks' => {'25' => 11, '50' => 57}, 'name' => 'solution_articles' },
        {'value' => 5, 'percentile_benchmarks' => {'25' => 25, '50' => 41}, 'name' => 'service_items' }
      ],
      'segment' => 'SMB',
      'agent_bucket' => '1-10'
    }
  end

  def recommended_features_response(recommendation)
    feature = recommendation['features'].first
    {}.tap do |response|
      feature_attributes = ExplorePlan::FEATURES[feature['name']]
      agent_bucket = ExplorePlan::RecommendedFeature::AGENT_BUCKET_MAP[recommendation['agent_bucket']]
      response[feature['name']] = feature.merge({
        'segment' => recommendation['segment'],
        'agent_bucket' => recommendation['agent_bucket'],
        'current_value' => feature_attributes[:current_value].call(@account),
        'binary' => false,
        'goal' => feature_attributes[:goal].to_s,
        'kpi_key' => ExplorePlan::KPI_CORRELATION.dig(recommendation['segment'], feature['name'], agent_bucket, :key),
        'kpi_percentage' => ExplorePlan::KPI_CORRELATION.dig(recommendation['segment'], feature['name'], agent_bucket, :percentage)
      })
    end
  end

  def master_list_key
    Redis::RedisKeys::EXPLORE_PLAN_FEATURE_RECOMMENDATIONS % { account_id: @account.id }
  end

  def user_skip_key
    Redis::RedisKeys::EXPLORE_PLAN_USER_SKIPPED_FEATURES_MAP % { account_id: @account.id, user_id: @agent.id }
  end

  def check_later_key
    Redis::RedisKeys::EXPLORE_PLAN_USER_CHECK_LATER_FEATURES_MAP % { account_id: @account.id, user_id: @agent.id }
  end

  def set_check_later_keys
    BaseRedis.sadd(check_later_key, 'canned_responses')
    BaseRedis.sadd(check_later_key, 'solution_articles')
    BaseRedis.sadd(check_later_key, 'service_items')
  end

  def skip_user_keys(user_keys = [])
    user_keys.each do |key|
      BaseRedis.sadd(user_skip_key, key)
    end
  end
end
