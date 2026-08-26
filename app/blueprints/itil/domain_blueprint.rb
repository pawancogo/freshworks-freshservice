# frozen_string_literal: true
class Itil::DomainBlueprint < ApplicationBlueprint
  view :public_api_index do
    fields :id, :name
  end
end
