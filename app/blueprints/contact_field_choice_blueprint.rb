# frozen_string_literal: true
class ContactFieldChoiceBlueprint < ApplicationBlueprint
  view :export do
    fields :value, :position, :api_name
  end
end
