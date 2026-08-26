class Itil::NestedFieldBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :name, :label, :level, :column_name
    field :custom_form_field_id, name: :field_id
  end

  view :skeleton do
    fields :field_type, :module_type
    field :workspace_id
  end

  view :central_heavy_fields do
    fields :deleted, :label, :level, :updated_at
    field :picklist_values_by_display_id, name: :choices
  end

  view :public_api_index do
    # added a seperate view for nested_fields for form fields api
    fields :name, :label, :level
  end

  view :private_api_index do
    include_view :public_api_index
    field :column_name
  end

  view :public_api_index_v2 do
    include_view :associated_skeleton
    field :name do |obj|
      obj.field_display_name
    end
    exclude :column_name
  end

  view :private_api_index_v2 do
    include_view :public_api_index_v2
    field(:label) { |obj, options| obj.translated_label(options[:unescape_html]) }
    field :label, name: :export_label do |obj, options|
      obj.translated_label(options[:unescape_html], true)
    end
    field :column_name
    field :placeholder, if: -> (field, _options) { Itil::ApiItilConstants::CHANGE_FORM_FIELD_CLASS.include?(field.module_type) } do |field|
      parent_field = field.custom_form_field
      (field.level == 2) ? parent_field.level2_placeholder : parent_field.level3_placeholder
    end
  end

  view :central_skeleton do
    field :deleted
  end

  view :config_export do
    fields :description, :level, :label, :api_name, :module_type
    field(:name) { |field| field.export_name }
  end
end
