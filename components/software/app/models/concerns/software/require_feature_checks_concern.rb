# frozen_string_literal: true
module Software::RequireFeatureChecksConcern
  extend ActiveSupport::Concern

  protected

  def requires_feature(features)
    feature_missed = nil
    features.each do |feature|
      if feature.is_a?(Array)
        next if current_account.features_any?(feature) # It requires any one of the features from list should be satisfied.
        feature_missed = true
      else
        next if current_account.features_included?(feature)
        feature_missed = true
      end
    end
    render_request_error(:require_feature, 403, feature: 'Cmdb,Saas App Management') if feature_missed
  end
end
