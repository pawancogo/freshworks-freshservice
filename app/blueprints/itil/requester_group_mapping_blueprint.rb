# frozen_string_literal: true
module Itil
  class RequesterGroupMappingBlueprint < ApplicationBlueprint
    view :central_skeleton do
      fields :requester_id, :group_id
    end
  end
end
