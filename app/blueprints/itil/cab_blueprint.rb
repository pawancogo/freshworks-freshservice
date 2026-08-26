# frozen_string_literal: true
module Itil
  class CabBlueprint < ApplicationBlueprint
    view :private_api do
      fields :id
      field(:name) { |group| CGI.unescapeHTML(group.name) }
    end

    view :public_index do
      include_view :private_api
      field :description
      fields :created_at, :updated_at
    end

    view :public_show do
      include_view :public_index
      field(:members) { |cab| cab.users.ids }
      association :users, name: :member_details, blueprint: UserBlueprint, view: :primary_contact_details,  if: -> (_obj, options) { options[:include]&.include?('member_details') }
    end

    view :config_export do
      fields :name, :description
      field :user_api_names do |obj|
        obj.users.map(&:api_name)
      end
    end

    view :config_dependencies do
      association :users, blueprint: InstanceManagement::EntityDependencyBlueprint do |cab, _options|
        cab.users.map.each { |user| user&.im_dependency_root }
      end
      transform InstanceManagement::DependencyTransformer
    end
  end
end
