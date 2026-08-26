class Helpdesk::TagBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    excludes :created_at, :updated_at
    fields :name
    field(:tag_uses_count) { |tag| tag.reload.tag_uses_count } # while creating ticket it will not load association so reload forces a fresh query to the database to retrieve the associated tag records.
  end

  view :central_heavy_fields do
    fields :workspace_ids
  end
end