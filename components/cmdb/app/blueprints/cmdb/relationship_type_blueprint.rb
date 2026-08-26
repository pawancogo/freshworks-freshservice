# frozen_string_literal: true
class Cmdb::RelationshipTypeBlueprint < ApplicationBlueprint
  view :public_api_index do
    include_view :basic
    fields :is_default, :description, :created_at, :updated_at
    field :forward_relationship, name: :downstream_relation
    field :backward_relationship, name: :upstream_relation
    field :impacts_downstream?, name: :downstream_impact
    field :impacts_upstream?, name: :upstream_impact
  end

  view :associated_skeleton do
    fields :description, :is_default
    field :forward_relationship, name: :downstream_relation
    field :backward_relationship, name: :upstream_relation
  end

  view :central_skeleton do
    field :impacts_downstream?, name: :downstream_impact
    field :impacts_upstream?, name: :upstream_impact
  end

  view :config_export do
    fields :forward_relationship, :backward_relationship, :description, :is_default, :additional_info
  end
end
