# frozen_string_literal: true
class LeaderboardQuestBlueprint < ApplicationBlueprint
  view :central_skeleton do
    fields :id, :name, :description, :active, :points, :quest_data, :badge_id, :created_at, :updated_at, :workspace_id
  end
end
