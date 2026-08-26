# frozen_string_literal: true
module Helpdesk
  class GroupAccessBlueprint < ApplicationBlueprint
    view :central_skeleton do
      fields :group_id, :access_id
      field(:updated_at) { |group_access| group_access.created_at }
    end
  end
end
