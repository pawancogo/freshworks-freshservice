# frozen_string_literal: true
module Itil
  class PicklistValueBlueprint < ApplicationBlueprint
    view :config_export do
      fields :value, :api_name, :position, :pickable_type
      field :sub_picklist_values, name: :sub_picklist_values_attributes, extractor: PicklistValueExtractor, blueprint: Itil::PicklistValueBlueprint, view: :config_export, if: ->(picklist, _options) { picklist.sub_picklist_values.present? }
    end
  end
end
