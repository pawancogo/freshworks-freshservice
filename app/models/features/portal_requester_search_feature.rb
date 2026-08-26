# frozen_string_literal: true
class PortalRequesterSearchFeature < Features::Feature
  after_commit -> { ::PortalConfigConcern.update_portal_config(self, :portal_requester_search) }, on: [:destroy, :create]
end
