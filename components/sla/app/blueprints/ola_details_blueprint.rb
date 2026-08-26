# frozen_string_literal: true
class OlaDetailsBlueprint < ApplicationBlueprint
  view :ola_details_show_view do
    field :escalation_enabled
    field :resolution_time, name: :resolve_within
    field :business_hours do |item|
      !item.override_bhrs
    end
    field :resolution_time_unit
  end

  view :associated_skeleton do
    excludes :created_at, :updated_at, :id
    fields :resolution_time, :resolution_time_unit
  end

  view :config_export do
    fields :name, :response_time, :resolution_time, :override_bhrs, :escalation_enabled, :response_time_unit, :resolution_time_unit
  end
end
