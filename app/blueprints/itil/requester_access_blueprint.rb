# frozen_string_literal: true
module Itil
  class RequesterAccessBlueprint < ApplicationBlueprint
    view :central_skeleton do
      fields :access_id, :permissible_id, :permissible_type, :permissible_type_name
      field(:updated_at) { |requester_access| requester_access.created_at  }
    end
  end
end
