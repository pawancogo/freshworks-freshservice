# frozen_string_literal: true
class Asset::CiTypeFieldValuesBlueprint < ApplicationBlueprint
  view :private_api_index do
    field :state_id, name: :id
    field :name
    field :is_default, name: :default
  end
end
