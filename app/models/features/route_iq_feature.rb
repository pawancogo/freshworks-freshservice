# frozen_string_literal: true

class RouteIqFeature < Features::Feature
  after_create :sync_to_route_iq_service

  def trigger_post_signup_callbacks
    sync_to_route_iq_service
  end

  private

  def sync_to_route_iq_service
    IntelligentAssignment::RouteIq::FeatureService.new(account_id).sync_to_route_iq_service
  end
end
