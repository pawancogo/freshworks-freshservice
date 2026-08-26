# frozen_string_literal: true
module Signature
    class UsageBlueprint < ApplicationBlueprint
      view :central_skeleton do
        fields :id, :sign_request_id, :requested_item_id, :ticket_id, :workspace_id, :status, :created_at, :updated_at
      end

      view :central_heavy_fields do
        include_view :central_skeleton
      end
    end
end
