# frozen_string_literal: true
class SlaDetailsBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    excludes :created_at, :updated_at, :id
    fields :priority, :response_time_unit, :resolution_time_unit
  end

  view :sla_details_show_view do
    fields :priority, :escalation_enabled
    field :response_time, name: :respond_within
    field :resolution_time, name: :resolve_within
    field :business_hours do |item|
      !item.override_bhrs
    end
  end

  view :config_export do
    fields :name, :priority, :response_time, :resolution_time, :override_bhrs, :escalation_enabled, :response_time_unit, :resolution_time_unit
  end

  view :private_api do
    fields :id, :name, :escalation_enabled, :override_bhrs,
           :resolution_time, :resolution_time_unit, :priority
    field :response_time, if: -> (_field_name, obj, _options) { obj.sla_policy.ticket? }
    field :response_time_unit, if: -> (_field_name, obj, _options) { obj.sla_policy.ticket? }
  end
end
