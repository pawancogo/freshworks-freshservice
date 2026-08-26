# frozen_string_literal: true

module Ticket
  class PromoteDemoteBlueprint < ApplicationBlueprint
    view :private_api do
      identifier :display_id, name: :id

      field :ticket_type
      field :human_display_id
    end
  end
end
