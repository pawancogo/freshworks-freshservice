# frozen_string_literal: true

module RiskProfiles
  class RiskProfileBlueprint < ApplicationBlueprint
    view :central_skeleton do
      fields :workspace_id, :id, :name, :module_type, :status, :api_name
    end

    view :central_heavy_fields do
      include_view :central_skeleton
      fields :description, :config, :score_conditions, :published_risk_profile_id
    end

    view :central_associations do
      association :workspace, blueprint: WorkspaceBlueprint, view: :workspace_association
    end

    view :detailed do
      fields :id, :name, :description, :module_type, :api_name,
             :config, :score_conditions, :created_at, :updated_at,
             :status, :workspace_id, :published_risk_profile_id, :associated_policy_count
    end

    # Same as :detailed plus score-conditions metadata (ShowService#meta). Pass `meta:` in render options.
    view :show do
      include_view :detailed
      field :meta, if: ->(_obj, options) { options.key?(:meta) } do |_risk_profile, options|
        options[:meta]
      end
    end

    view :draft do
      fields :id, :name, :description, :module_type, :status, :workspace_id, :published_risk_profile_id
    end

    view :index do
      fields :id, :name, :description, :module_type, :api_name,
             :config, :score_conditions, :created_at, :updated_at,
             :status, :workspace_id, :published_risk_profile_id, :associated_policy_count
      association :draft_risk_profile, blueprint: RiskProfileBlueprint, view: :draft
    end

    # Sandbox export must match SandboxManagement::ChangeRiskProfileConfiguration#export (view: :config_export).
    view :config_export do
      fields :name, :description, :module_type, :api_name, :config, :score_conditions,
             :status, :published_risk_profile_id
      transform ChangeRiskProfileTransformer
    end

    view :config_dependencies do
      field :dependencies do |_risk_profile, _options|
        []
      end
      transform InstanceManagement::DependencyTransformer
    end
  end
end
