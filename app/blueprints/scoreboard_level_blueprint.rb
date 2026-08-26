# frozen_string_literal: true
class ScoreboardLevelBlueprint < ApplicationBlueprint
  view :central_skeleton do
    fields :id, :name, :points, :created_at, :updated_at, :workspace_id
  end
end
