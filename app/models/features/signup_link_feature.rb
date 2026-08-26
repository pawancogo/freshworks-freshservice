# frozen_string_literal: true
class SignupLinkFeature < Features::Feature
  after_commit -> { ::PortalConfigConcern.update_portal_config(self, :signup_link) }, on: [:destroy, :create]
end
