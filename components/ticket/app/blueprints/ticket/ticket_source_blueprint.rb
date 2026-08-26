class Ticket::TicketSourceBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :choice_id, :value, :position,:visible, :default
  end
  view :config_export do
    fields :visible, :default, :api_name, :position, :field_type, :choice_id
    field :value, name: :name
  end
end