# frozen_string_literal: true
class SlaPolicyBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    excludes :created_at, :updated_at, :account_id
    fields :name, :position, :is_default, :active, :deleted, :parent_entity, :workspace_id
  end

  view :central_associations do
    association :sla_details, blueprint: SlaDetailsBlueprint, view: :associated_skeleton
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association
  end

  view :sla_index_view do
    fields :id, :name, :position, :is_default, :active, :deleted, :parent_entity
    field :workspace_id, account_mode: :itsm
    field :workspace_ids, account_mode: :msp do |sla_policy, _options|
      Array(sla_policy.workspace_id)
    end
    field :description
    association :sla_details, name: :sla_targets, blueprint: SlaDetailsBlueprint, view: :sla_details_show_view
    field :fetch_conditions, name: :applicable_to
    field :fetch_escalations, name: :escalation
    fields :created_at, :updated_at
  end

  view :config_export do
    fields :name, :description, :is_default, :escalations, :conditions, :active, :deleted, :policy_type, :parent_entity, :position
    transform SlaPolicyTransformer
    association :sla_details, name: :sla_details_attributes, blueprint: SlaDetailsBlueprint, view: :config_export
  end

  view :config_dependencies do
    field :dependencies do |sla, _options|
      SlaPolicyTransformer.new.transform_dependency(sla.attributes.with_indifferent_access, sla)
    end
    transform InstanceManagement::DependencyTransformer
  end

  view :basic do
    fields :id, :name, :is_default, :active, :position, :description, :workspace_id
  end

  view :private_api do
    include_view :basic
    association :sla_details, blueprint: SlaDetailsBlueprint, view: :private_api
    field :conditions
    field :escalations
    field :workspace_id
  end
end
