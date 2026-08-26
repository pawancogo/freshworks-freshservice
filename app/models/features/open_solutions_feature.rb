# frozen_string_literal: true
class OpenSolutionsFeature < Features::Feature
  after_commit -> { ::PortalConfigConcern.update_portal_config(self, :open_solutions) }, on: [:destroy, :create]
end
