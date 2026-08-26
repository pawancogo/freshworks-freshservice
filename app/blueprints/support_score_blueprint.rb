# frozen_string_literal: true

class SupportScoreBlueprint < ApplicationBlueprint
  view :agents_leaderboard do
    field :user_id, name: :id
    field :first_name do |obj|
      obj.user.first_name
    end
    field :last_name do |obj|
      obj.user.last_name
    end
    field :tot_score, name: :points
    field :workspace_id
  end

  view :groups_leaderboard do
    field :group_id, name: :id
    field :group_name, name: :name
    field :tot_score, name: :points
    field :workspace_id
  end
end
