# frozen_string_literal: true

class OnboardingDataBlueprint < ApplicationBlueprint
  view :support do
    fields :actor_id, :created_at, :updated_at, :item_data
    field :field_info do |onboarding_data, _options|
      onboarding_data.field_info(transform_entity_attachments: true)
    end
  end
end
