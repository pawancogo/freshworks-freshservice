# frozen_string_literal: true
class OffboardingDataBlueprint < ApplicationBlueprint
  view :support do
    fields :actor_id, :created_at, :updated_at
    field :field_info do |offboarding_data, _options|
      offboarding_data.field_info(transform_entity_attachments: true)
    end
    field :asset_data do |offboarding_data, _options|
      offboarding_data.asset_data(transform_entity_attachments: true)
    end
    field :software_data do |offboarding_data, _options|
      offboarding_data.software_data(transform_entity_attachments: true)
    end
  end
end
