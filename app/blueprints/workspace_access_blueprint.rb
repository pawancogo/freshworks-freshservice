# frozen_string_literal: true
class WorkspaceAccessBlueprint < ApplicationBlueprint
  view :central_skeleton do
    fields :workspace_id, :access_id
  end
end
