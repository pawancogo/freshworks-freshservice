# frozen_string_literal: true

module Helpdesk
  class AccessBlueprint < ApplicationBlueprint
    view :central_skeleton do
      fields :accessible_id, :accessible_type, :access_type_name
    end
  end
end
