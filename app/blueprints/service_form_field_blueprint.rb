class ServiceFormFieldBlueprint < ApplicationBlueprint
  view :private_api_show do
    field :id
    include_view :public_api_show
  end

  view :public_api_show do
    fields :placeholder, :label, :name, :position, :required, :default
    field :api_field_type, name: :field_type
    field :data_source, if: ->(obj, _option) { obj.all_lookup_field? }
    field :nested_levels, name: :nested_fields, if: ->(obj, _option) { obj.dependent? }
    field :nested_choices, name: :nested_field_choices, if: ->(obj, _option) { obj.dependent? }
    field :choices_list, name: :choices, if: ->(obj, _option) { obj.dropdown_check? }
    transform EmployeeOnboarding::DynamicSectionTransformer
    exclude :created_at
    exclude :updated_at
  end

  view :config_export do
    fields :name, :label, :type , :default, :deleted, :required, :visible, :editable, :column_type_blob, :internal, :placeholder, :field_options
    association :choices, blueprint: ServiceFormFieldChoiceBlueprint, view: :config_export, name: :choices
  end
end
