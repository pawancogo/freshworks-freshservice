# frozen_string_literal: true

class FeatureRecommendationsController < ApiApplicationController
  skip_before_action :load_object

  around_replica_for(actions: %i[most_recommended recommended_features not_interested])
  before_action :check_feature
  before_action :validate_filter_params, only: [:not_interested]
  before_action :validate_params, only: [:recommended_features]

  # GET api/_/explore-plan/feature-recommendations/most-recommended
  def most_recommended
    if most_recommended_feature
      @response_data = { feature_recommendation: most_recommended_feature }
      render '/response', status: :ok
    else
      log_and_render_404
    end
  end

  # GET api/_/explore-plan/feature-recommendations/recommended-features?goal=improve_agent_productivity, enhance_end_user_experience, resolve_tickets_faster
  def recommended_features
    if features_by_goal.present?
      @response_data = { feature_recommendation: features_by_goal }
      render '/response', status: :ok
    else
      log_and_render_404
    end
  end

  def not_interested
    BaseRedis.sadd(not_interested_key, params[cname][:feature_name])
    head :ok
  end

  private

  def check_feature
    return if current_account.explore_plan_enabled?
    render_base_error(:explore_plan_not_supported, :forbidden)
  end

  def scoper
    @_scoper ||= current_account.feature_recommendations
  end

  def validate_filter_params
    params.require(cname).permit(:type, :feature_name)
    input_params = FeatureRecommendationValidator.new(params[cname].merge(action: action))
    render_custom_errors(input_params, true) if input_params.invalid?(action)
  end

  def validate_params
    validator = FeatureRecommendationValidator.new(params)
    render_custom_errors(validator, true) unless validator.valid?(action)
  end

  def most_recommended_feature
    @_most_recommended_feature ||= scoper.most_recommended
  end

  def features_by_goal
    @_features_by_goal ||= scoper.recommended_features(goal: params[:goal])
  end

  def not_interested_key
    @not_interested_key ||= Redis::RedisKeys.const_get("EXPLORE_PLAN_USER_#{params[:type].upcase}_FEATURES_MAP") % { account_id: current_account.id, user_id: current_user.id }
  end
end
