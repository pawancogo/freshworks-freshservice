# frozen_string_literal: true

class ExplorePlan::MostRecommended
  def initialize(feature_recommendation:)
    @feature_recommendation = feature_recommendation.all || {}
    @features = @feature_recommendation['features']
    @account = Account.current
    @user = User.current
  end

  def call
    return most_recommended_feature.merge(internal_attributes) if most_recommended_feature
    clear_user_skip_list
    most_recommended_feature.merge(internal_attributes) if most_recommended_feature
  end

  private

  def most_recommended_feature
    return if @features.blank?
    @_most_recommended_feature ||= filtered_features.find { |feature| low_usage_feature?(feature) }
  end

  def internal_attributes
    feature_attributes = ExplorePlan::FEATURES[most_recommended_feature['name']]
    {
      segment: @feature_recommendation['segment'],
      agent_bucket: @feature_recommendation['agent_bucket'],
      binary: feature_attributes['binary'] || most_recommended_feature.dig('percentile_benchmarks', '25').to_i < 2,
      goal: feature_attributes['goal'],
      total_recommended_features: @features.count
    }
  end

  def filtered_features
    @_filtered_features ||= @features.select { |feature| trim_not_interested.include?(feature['name']) }
  end

  def low_usage_feature?(feature)
    validation = ExplorePlan::FEATURES[feature['name'].to_sym]
    validation && validation[:validate].call(@account) && check_usage(validation, feature)
  end

  def check_usage(validation, feature)
    current_value = validation[:current_value].call(@account)
    validation[:binary] ? current_value < 1 : current_value < feature.dig('percentile_benchmarks', '25').to_i
  end

  def trim_not_interested
    @_trim_not_interested ||= begin
      if user_filtered_recommendations.present?
        user_filtered_recommendations
      else
        clear_user_skip_list
        filter_permanently_skipped_features
      end
    end
  end

  def filter_permanently_skipped_features
    @_filter_permanently_skipped_features ||= feature_list - user_skipped_features
  end

  def user_filtered_recommendations
    @_user_filtered_recommendations ||= filter_permanently_skipped_features - check_later_features
  end

  def feature_list
    @_feature_list ||= @features.map { |feature| feature['name'] } & ExplorePlan::FEATURES.keys
  end

  def user_skipped_features
    @_user_skipped_features ||= BaseRedis.smembers(Redis::RedisKeys::EXPLORE_PLAN_USER_SKIPPED_FEATURES_MAP % { account_id: @account.id, user_id: @user.id })
  end

  def check_later_features
    @_check_later_features ||= BaseRedis.smembers(Redis::RedisKeys::EXPLORE_PLAN_USER_CHECK_LATER_FEATURES_MAP % { account_id: @account.id, user_id: @user.id })
  end

  def clear_user_skip_list # Need to change
    unset_memoized_variables
    BaseRedis.remove_key(Redis::RedisKeys::EXPLORE_PLAN_USER_CHECK_LATER_FEATURES_MAP % { account_id: @account.id, user_id: @user.id })
  end

  def unset_memoized_variables
    @_most_recommended_feature = nil
    @_filtered_features = nil
    @_trim_not_interested = nil
    @_user_filtered_recommendations = nil
    @_check_later_features = nil
  end
end
