# frozen_string_literal: true
class LegoFieldBlueprint < ApplicationBlueprint
  view :config_export do
    transform LegoFieldTransformer
  end

  view :config_dependencies do
    field :dependencies do |lego_field, _options|
      LegoFieldTransformer.new.transform_dependency({}, lego_field)
    end
    transform InstanceManagement::DependencyTransformer
  end
end
