# frozen_string_literal: true
class Contract::ContractTypeFieldBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :column_name, :field_type, :name, :label, :position, :deleted
    field :type_id, name: :contract_type_id
  end

  view :public_api_fields do
    fields :label, :name, :required

    field :field_type do |contract_type_field|
      contract_type_field.field_type_value
    end
    field :data_type do |contract_type_field|
      contract_type_field.data_type_value
    end
    field :visible_in_renewal
    field :default_field?, name: :default_field
    fields :created_at, :updated_at
    transform Contract::ContractTypeFieldChoicesTransformer
  end
end
