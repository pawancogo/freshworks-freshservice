class Release::ReleaseStatsBlueprint < ApplicationBlueprint

  view :associated_skeleton do
  	excludes :id, :created_at, :updated_at
    fields :completed_at, :onhold_at, :inprogress_at, :incomplete_at
  end

end