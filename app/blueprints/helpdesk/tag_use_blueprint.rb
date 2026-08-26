class Helpdesk::TagUseBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    excludes :created_at, :updated_at
    fields :tag_id, :taggable_id, :taggable_type, :workspace_id
  end

end