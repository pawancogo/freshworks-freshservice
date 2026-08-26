# frozen_string_literal: true
module IntelligentAssignment
  class PolicyBlueprint < ApplicationBlueprint
    view :common do
      fields :id, :name, :description, :module_type, :workspace_id, :created_by, :updated_by, :created_at, :updated_at
      include_view :policy_state_fields
    end

    view :policy_state_fields do
      fields :position, :data, :active, :deactivated
    end

    view :toggle do
      fields :id, :active
    end

    view :central_heavy_fields do
      include_view :policy_state_fields
    end

    view :central_skeleton do
      include_view :common
    end

    view :policy_configuration_data do
      field :load_weight, name: :load
      field :skill_weight, name: :skill
      field :availability
    end

    view :config_export do
      fields :name, :description, :position, :data, :module_type, :active
      transform IntelligentAssignment::PolicyTransformer
    end
  end
end
