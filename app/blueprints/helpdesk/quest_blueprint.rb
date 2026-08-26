# frozen_string_literal: true
module Helpdesk
  class QuestBlueprint < ApplicationBlueprint
    view :private_api_index do
      include_view :basic
      fields :name, :description, :points
      field :achieved do |obj|
        !obj.achieved.zero?
      end
      field :badge do |obj|
        Gamification::Quests::Badges::BADGES_ID_AND_NAME_BY_ID[obj.badge_id]
      end
      field :workspace_id
    end
  end
end
