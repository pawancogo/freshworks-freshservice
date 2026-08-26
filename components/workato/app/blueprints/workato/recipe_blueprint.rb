# frozen_string_literal: true
module Workato
  class RecipeBlueprint < ApplicationBlueprint
    view :skeleton do
      fields :name, :description, :running
    end

    view :private_api_index do
      include_view :skeleton
    end
  end
end
