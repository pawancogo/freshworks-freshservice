# frozen_string_literal: true

module InstanceManagement
  class RemoteEntityDependencyBlueprint < Blueprinter::Base
    field :id, name: :entity_id

    field :title

    field :api_name do |object|
      object.safe_send(:entity_api_name)
    end

    field :workspace_api_name

    field :entity_type

    field :module_type

    field :parent_entity_api_name

    field :parent_ws_api_name

    field :parent_module_type

    field :visible
  end
end
