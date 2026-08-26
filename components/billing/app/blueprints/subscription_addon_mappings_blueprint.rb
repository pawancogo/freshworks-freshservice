# frozen_string_literal: true
class SubscriptionAddonMappingsBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    excludes :created_at, :updated_at

    fields :id, :quantity

    field :addon_name do |obj|
      obj.subscription_addon.name
    end
  end
end
