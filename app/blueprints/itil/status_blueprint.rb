class Itil::StatusBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :status_id, :name
  end

  view :skeleton do
    fields :status_id, :name, :deleted, :position
    field :custom_field_id, name: :field_id
    field :custom_field_type, name: :field_type
    field :is_default, name: :default
  end

  view :config_export do
    fields :name, :is_default, :custom_field_type, :position, :deleted, :api_name, :sla_timer
    field :status_id do |field|
      field.status_id if field.is_default
    end
  end
end