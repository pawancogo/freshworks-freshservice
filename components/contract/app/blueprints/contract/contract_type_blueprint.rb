# frozen_string_literal: true
class Contract::ContractTypeBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :name, :contract_type_id
  end

  view :central_skeleton do
    field :approval_required
  end

  view :central_heavy_fields do
    field :description
  end

  view :public_api_index do
    field :contract_type_id, name: :id
    fields :name, :description
    field :approval_required, name: :needs_approval
    field :is_default
    fields :created_at, :updated_at
  end
end
