# frozen_string_literal: true
class Itil::SharedPicklistValueBlueprint < ApplicationBlueprint
  view :choices do
    fields :id, :display_id
    field :value
    # Adding label field to send translated value to UI
    field :value, name: :label, extractor: CustomLocaleExtractor, column: :value
    field :sub_picklist_values, name: :nested_options, extractor: PicklistValueExtractor, blueprint: Itil::SharedPicklistValueBlueprint, view: :choices
  end

  view :config_export do
    field :value, name: :label
    fields :position, :api_name
    field :sub_picklist_values, name: :nested_options, extractor: PicklistValueExtractor, blueprint: Itil::SharedPicklistValueBlueprint, view: :config_export
  end

  view :skeleton do
    fields :value, :display_id, :position
  end
end
