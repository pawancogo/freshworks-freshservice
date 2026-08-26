# frozen_string_literal: true
class OlaPolicyBlueprint < ApplicationBlueprint
  view :ola_common_view do
    include_view :basic
    fields :name, :position, :is_default, :active, :deleted, :description
    field :parent_entity_key_to_value_mapper, name: :parent_entity
  end

  view :ola_full_view do
    include_view :ola_common_view
    field :fetch_conditions, name: :applicable_to
    field :fetch_escalations, name: :escalation
    fields :created_at, :updated_at, :workspace_id
    association :ola_details, name: :ola_targets, blueprint: OlaDetailsBlueprint, view: :ola_details_show_view
  end

  view :ola_list_view do
    include_view :ola_common_view
    field :workspace_id
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association
    excludes :deleted
    field :can_default_policy_be_disabled?, name: :disable, if: -> (obj, _item) { obj.is_default? && obj.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
  end

  view :activated_ola_policy_view do
    fields :name, :active
  end

  view :associated_skeleton do
    fields :name, :position, :is_default, :active, :deleted, :workspace_id
  end

  view :central_associations do
    association :ola_details, blueprint: OlaDetailsBlueprint, view: :associated_skeleton
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association
  end

  view :config_export do
    fields :name, :description, :is_default, :escalations, :conditions, :active, :deleted, :policy_type, :parent_entity, :position
    transform OlaPolicyTransformer
    association :ola_details, name: :ola_details_attributes, blueprint: OlaDetailsBlueprint, view: :config_export
  end

  view :config_dependencies do
    field :dependencies do |ola, _options|
      OlaPolicyTransformer.new.transform_dependency(ola.attributes.with_indifferent_access, ola)
    end
    transform InstanceManagement::DependencyTransformer
  end
end
