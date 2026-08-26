# frozen_string_literal: true
class ScoreboardRatingBlueprint < ApplicationBlueprint
  view :central_skeleton do
    fields :id, :resolution_speed, :score, :created_at, :updated_at, :workspace_id
  end
end
