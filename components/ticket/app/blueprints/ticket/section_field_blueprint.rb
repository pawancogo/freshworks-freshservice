# frozen_string_literal: true
module Ticket
  class SectionFieldBlueprint < ApplicationBlueprint
    view :config_export do
      association :base_field, blueprint: ::Ticket::TicketFieldBlueprint, view: :base_export
      field :position
    end
  end
end
