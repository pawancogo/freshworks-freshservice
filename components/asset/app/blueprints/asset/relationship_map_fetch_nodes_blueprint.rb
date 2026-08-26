# frozen_string_literal: true
class Asset::RelationshipMapFetchNodesBlueprint < ApplicationBlueprint
  view :asset do
    fields :id, :display_id, :name
  end

  view :requester do
    fields :id, :name, :email
  end

  view :agent do
    fields :id, :name, :email
  end

  view :department do
    fields :id, :name
  end

  view :application do
    fields :id, :name
  end
end
