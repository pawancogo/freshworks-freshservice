class Asset::AssetTypeFieldsBlueprint < ApplicationBlueprint
  extend ::Itil::BlueprintHelpers::LookupField

  view :associated_skeleton do
    field :ci_type_id, name: :asset_type_id
    field :name do |field|
      Cmdb::CmdbConstants::DEFAULT_ASSOCIATED_DROPDOWN_FIELD_NAME_MAPPING[field[:name].to_sym] || field[:name]
    end
    fields :label, :required, :is_unique
    field :col_type, name: :field_type do |field|
      field.is_a?(Hash) ? field[:col_type] : (field.nested_field? ? field.field_type : (field.lookup_field? ? 'lookup' : field.dom_type))
    end
    field :data_type do |field|
      if Cmdb::CmdbConstants::DEFAULT_ASSOCIATED_DROPDOWN_FIELD_NAME_MAPPING.key?(field[:name].to_sym) || field[:field_type] == 'custom_lookup'
        Cmdb::CmdbConstants::COLTYPE_VS_DATATYPE[:bigint]
      else 
        field[:field_type] == "default_asset_state" ? Cmdb::CmdbConstants::COLTYPE_VS_DATATYPE[:dropdown] : Cmdb::CmdbConstants::COLTYPE_VS_DATATYPE[field[:col_type].to_sym]
      end
    end
    field :is_preset_field, name: :default_field
    field :field_choices, name: :choices, if: ->(field, options) { field[:field_choices].present? || (!field.is_a?(Hash) && field.field_choices.present?) }
    association :nested_fields, name: :levels, blueprint: Asset::AssetNestedFieldsBlueprint, view: :associated_skeleton, if: ->(field, options) { !field.is_a?(Hash) && field.nested_field? }
    field :lookup_config, if: ->(field, _options) { Current.private_api? && field[:field_type] == 'custom_lookup' } do |field|
      lookup_config(field, { module: 'asset' })
    end
  end

  view :private_api_skeleton do
    include_view :public_api
    exclude :field_choices # Excluded this field from associated skeleton view as in private response the choices are required in hash format. And also the choices for aws_account field is included in private response.
    field :choices, if: ->(field, _options) { field[:field_choices].present? || (!field.is_a?(Hash) && field.field_choices_hash.present?) } do |field|
      field[:field_choices].presence || field.field_choices_hash
    end
  end
end
