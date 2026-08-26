# frozen_string_literal: true
class MetricsController < ApiApplicationController
  skip_before_action :load_object

  def post_metrics
    metrics_service.call
    head :ok
  end

  private

  def metrics_service
    validate_params
    MetricsService.new(params: params)
  end

  def validate_params
    params.permit!
  end
end
