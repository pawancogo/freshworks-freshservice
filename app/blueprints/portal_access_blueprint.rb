# frozen_string_literal: true

class PortalAccessBlueprint < ApplicationBlueprint
  view :central_skeleton do
    fields :id, :portal_id, :visible_id, :visible_type
  end
end
