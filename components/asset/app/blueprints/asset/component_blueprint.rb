#frozen_string_literal: true
class Asset::ComponentBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    field :component_type do |obj|
      Asset::ComponentConstants::COMP_LABEL_BY_ID[obj.component_type]
    end
    field :component_data do |obj|
    	obj.data_set.values
    end
  end
end
