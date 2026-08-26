# frozen_string_literal: true
class RequestForChangeFeature < Features::Feature
  after_commit -> { ::PortalConfigConcern.update_portal_config(self, :request_for_change) }, on: [:destroy, :create]
end
