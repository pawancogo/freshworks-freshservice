# frozen_string_literal: true
class Ticket::PicklistValueBlueprint < ApplicationBlueprint
  view :choices do
    include_view :basic
    field :value, extractor: CustomLocaleExtractor, column: :value
  end

  view :choices_with_display_id do
    include_view :choices
    field :display_id
    field :value
    # Adding label field to send translated value to UI
    field :value, name: :label, extractor: CustomLocaleExtractor, column: :value
    field :id, name: :internal_id
  end

  view :choices_with_nested_values do
    include_view :choices_with_display_id
    field :sub_picklist_values, name: :nested_options, extractor: PicklistValueExtractor
  end

  view :multiselect_dropdown do
    include_view :choices_with_display_id
    excludes :display_id
    field :display_id, name: :id
  end

  view :config_export do
    fields :value, :api_name, :position
    field :sub_picklist_values, name: :sub_picklist_values_attributes, extractor: PicklistValueExtractor, view: :config_export, if: ->(picklist, _options) { picklist.sub_picklist_values.present? }
  end
end
