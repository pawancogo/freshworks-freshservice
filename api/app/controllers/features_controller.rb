# frozen_string_literal: true
class FeaturesController < ApiApplicationController
  include SanitizeSerializeValues
  skip_before_action :load_object, only: [:filter, :index, :advanced_itam]
  skip_before_action :check_privilege, :check_day_pass_usage_with_user_time_zone, only: :index
  around_replica_for(actions: %i[advanced_itam])
  before_action :validate_filter_params, only: [:filter, :index]

  def filter
    # Remove this endpoint after checking with Legion on this endpoint's usage
    @response_data = { features: {}, pod: PodConfig['CURRENT_POD'] }
    features_to_filter.each do |feat|
      @response_data[:features][feat] = current_account.feature_from_cache[feat&.to_sym] || false
    end
    render '/response'
  end

  def index
    @response_data = { features: [] }
    @response_data[:features] = features_to_filter.each_with_object([]) do |feat, arr|
      arr << {
        flag_name: feat,
        presence: current_account.account_additional_settings_from_cache.flags[feat] || current_account.feature_from_cache[feat&.to_sym] || false
      }
    end
    render '/response'
  end

  def advanced_itam
    @response_data = { presence: current_account.itam_advanced?, configuration: fetch_d42_job_endpoints }
    render '/response'
  end

  private

  def fetch_d42_job_endpoints
    Config.send(:get_from_cache, :device42_discovery)&.config.to_h
  end

  def features_to_filter
    sanitize_value(params[:name].split(','))
  end

  def validate_filter_params
    params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *FeatureConstants::PERMITTED_PARAMS)
    @feature_filter = FeatureFilterValidation.new(params)
    render_errors(@feature_filter.errors, @feature_filter.error_options) unless @feature_filter.valid?
  end
end
