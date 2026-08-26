# frozen_string_literal: true
class RoleBlueprint < ApplicationBlueprint
  extend RolesHelper

  view :basic do
    field :name
  end

  view :central_heavy_fields do
    field :description
    field :privileges do |role|
      combined_abilities(role)
    end
  end

  view :skeleton do
    field :default
    field :role_type
  end

  view :public_api do
    include_view :skeleton
    field :description
    field :privileges do |role|
      combined_abilities_for_api(role)
    end
  end

  view :api_v2_show_private do
    include_view :skeleton
    fields :id
    transform LocalizeRoleTransformer
    field :privileges do |role|
      combined_abilities_for_api(role)
    end
  end

  view :api_v2_index_private do
    include_view :api_v2_show_private
    transform LocalizeRoleTransformer
    field :user_count do |role, options|
      options[:user_count][role.id]
    end
    field :name, name: :default_name
  end

  view :config_export do
    fields :name, :description, :default, :role_type
    field :privileges do |role|
      combined_abilities(role)
    end
  end
end
