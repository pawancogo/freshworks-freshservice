# frozen_string_literal: true

class AddressBlueprint < ApplicationBlueprint
  view :config_export do
    fields :address1, :country, :state, :city, :zip
  end
end
