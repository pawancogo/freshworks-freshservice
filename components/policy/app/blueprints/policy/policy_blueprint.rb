# frozen_string_literal: true

module Policy
  class PolicyBlueprint < ApplicationBlueprint
    # Lightweight view for the nested draft — no recursion, no detail fields.
    view :draft_summary do
      fields :id, :name, :description, :status, :active, :position
    end

    view :common do
      fields :id, :name, :description, :module_type, :policy_type, :workspace_id,
             :created_by, :updated_by, :created_at, :updated_at, :position, :active,
             :is_default, :status, :api_name
      include_view :policy_detail_fields
      association :draft_policy, blueprint: ::Policy::PolicyBlueprint, view: :draft_summary
    end

    view :policy_detail_fields do
      field :condition_data do |policy|
        policy.condition_data
      end
      field :action_data do |policy|
        policy.action_data
      end
    end

    view :public_api_show do
      include_view :common
    end

    view :public_api_index do
      include_view :common
    end

    view :private_api_show do
      include_view :public_api_show
    end

    view :private_api_index do
      include_view :public_api_index
    end
  end
end
