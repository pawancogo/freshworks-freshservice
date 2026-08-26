# frozen_string_literal: true

class ExplorePlan::RecommendedFeature
  AGENT_BUCKET_MAP = {
    '1-10' => :less_than10,
    '11-20' =>  :less_than20,
    '21-50' =>  :less_than50,
    '51-100' =>  :less_than100,
    '>100' =>  :more_than100,
    'More than 100' => :more_than100
  }

  def initialize(feature_recommendation:, goal:)
    @feature_recommendation = feature_recommendation.all || {}
    @features = @feature_recommendation['features']
    @goal = goal
    @account = Account.current
  end

  def call(feature_name = nil)
    return unless @features
    filtered_features.each_with_object({}) do |feature, output|
      output[feature['name']] = enrich_feature(feature)
    end
  end

  private

  def filtered_features
    @goal ? features_by_goal : features_by_first_goal
  end

  def features_by_goal
    @features.select { |feature| feature['name'].in?(features_in_goal) && valid_feature?(feature) }
  end

  def features_in_goal
    ExplorePlan::GOALS[@goal]
  end

  def features_by_first_goal
    @features.select { |feature| feature['name'].in?(ExplorePlan::GOALS.first[1]) && valid_feature?(feature) }
  end

  def valid_feature?(feature)
    ExplorePlan::FEATURES[feature['name']][:validate].call(@account)
  end

  def enrich_feature(feature)
    feature_attributes = ExplorePlan::FEATURES[feature['name']]
    feature.deep_dup.tap do |enriched|
      enriched['goal'] = feature_attributes[:goal]
      enriched['current_value'] = feature_attributes[:current_value].call(@account)
      enriched['binary'] = feature_attributes[:binary] || enriched.dig('percentile_benchmarks', '25').to_i < 2
      enriched['kpi_key'] = kpi_key(enriched)
      enriched['kpi_percentage'] = kpi_percentage(enriched)
      enriched['agent_bucket'] = @feature_recommendation['agent_bucket']
      enriched['segment'] = @feature_recommendation['segment']
    end
  end

  def kpi_key(feature)
    ExplorePlan::KPI_CORRELATION.dig(@feature_recommendation['segment'], feature['name'], agent_bucket(feature), :key)
  end

  def kpi_percentage(feature)
    ExplorePlan::KPI_CORRELATION.dig(@feature_recommendation['segment'], feature['name'], agent_bucket(feature), :percentage)
  end

  def agent_bucket(feature)
    AGENT_BUCKET_MAP[@feature_recommendation['agent_bucket']]
  end
end
