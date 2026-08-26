class Ticket::TicketStatusBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :status_id, :name
  end

  view :skeleton do
    fields :status_id, :name, :deleted, :position,
           :stop_sla_timer, :customer_display_name
    field :ticket_field_id, name: :field_id
    field :is_default, name: :default
  end

  view :config_export do
    fields :name, :customer_display_name, :stop_sla_timer, :is_default, :position, :api_name, :deleted
    field :status_id do |field|
      field.status_id if field.is_default
    end
  end

  view :central_heavy_fields do
    fields :deleted, :position, :stop_sla_timer, :customer_display_name, :updated_at
  end
end
