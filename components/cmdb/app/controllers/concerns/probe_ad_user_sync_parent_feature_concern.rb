# frozen_string_literal: true

# Gates probe / native-discovery AD user sync flows on CMDB by default, or on
# hardware_asset_management when the ad_user_sync_for_advanced_itam ERM flag is on.
module ProbeAdUserSyncParentFeatureConcern
  extend ActiveSupport::Concern

  included do
    before_action :require_ad_user_sync_feature
  end

  private

  def require_ad_user_sync_feature
    req_feature = ((current_account.ad_user_sync_for_advanced_itam? && current_account.itam_powered_from_device42?) ? :hardware_asset_management : :cmdb)
    requires_feature(req_feature, require_json_response_on_feature_absence?)
  end

  def require_json_response_on_feature_absence?
    false
  end
end
