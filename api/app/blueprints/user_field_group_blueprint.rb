# frozen_string_literal: true

class UserFieldGroupBlueprint < ApplicationBlueprint
  view :basic do
    fields :id, :name, :label, :default, :visibility
  end

  view :private_api do
    include_view :basic
    fields :view_access_role_ids, :edit_access_role_ids
  end

  view :central_skeleton do
    fields :name, :label, :form_id, :default, :visibility, :api_name, :created_at, :updated_at
  end

  view :central_heavy_fields do
    include_view :central_skeleton
  end

  view :associated_skeleton do
    include_view :basic
  end

  view :config_export do
    fields :name, :label, :default, :visibility
    field :view_access_roles_api_names do |obj|
      obj.view_access_roles.map(&:api_name)
    end
    field :edit_access_roles_api_names do |obj|
      obj.edit_access_roles.map(&:api_name)
    end
  end

  view :config_dependencies do
    association :view_access_roles, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :edit_access_roles, blueprint: InstanceManagement::EntityDependencyBlueprint
    transform InstanceManagement::DependencyTransformer
  end
end
