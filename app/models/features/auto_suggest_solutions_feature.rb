# frozen_string_literal: true
class AutoSuggestSolutionsFeature < Features::Feature
  after_commit -> { ::PortalConfigConcern.update_portal_config(self, :auto_suggest_solutions) }, on: [:destroy, :create]
end
