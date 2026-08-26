# frozen_string_literal: true

module InstanceManagement
  class EntityDependencyBlueprint < Blueprinter::Base
    field :id, name: :entity_id

    field :title do |object|
      object.safe_send(:configuration_label)
    end

    field :api_name do |object|
      object.safe_send(:entity_api_name)
    end

    field :workspace_api_name do |object|
      object.safe_send(:ws_api_name)
    end

    field :entity_type do |object|
      object.class.name
    end

    field :module_type do |object|
      object.safe_send(:configuration_name)
    end

    field :parent_entity_api_name do |object|
      object.respond_to?(:im_parent) ? object.im_parent&.try(:api_name) : nil
    end

    field :parent_ws_api_name do |object|
      object.respond_to?(:im_parent) ? object.im_parent&.safe_send(:ws_api_name) : nil
    end

    field :parent_module_type do |object|
      object.respond_to?(:im_parent) ? object.im_parent&.safe_send(:configuration_name) : nil
    end

    # when configuration is not present we need to use this data for configuration creation
    field :visible do |object|
      object.respond_to?(:im_visibility) ? object.im_visibility : true
    end
  end
end
