# frozen_string_literal: true
class AnonymousTicketsFeature < Features::Feature
  after_commit -> { ::PortalConfigConcern.update_portal_config(self, :anonymous_tickets) }, on: [:destroy, :create]
end
