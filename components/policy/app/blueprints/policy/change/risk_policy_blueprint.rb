# frozen_string_literal: true

module Policy
  module Change
    class RiskPolicyBlueprint < ::Policy::PolicyBlueprint
      view :central_skeleton do
        fields :workspace_id, :id, :name, :module_type, :policy_type, :status, :api_name
      end

      view :central_heavy_fields do
        include_view :central_skeleton
        fields :description, :published_policy_id, :active, :position, :is_default
        include_view :policy_detail_fields
      end

      def self.policy_change_risk_profile_entity_dependencies(policy)
        return [] unless policy.respond_to?(:action_data)

        ad = policy.action_data.to_h.deep_symbolize_keys
        refs = []
        rp = ad.dig(:risk_assessment_sources, :risk_profile)
        refs << rp[:id] if rp.is_a?(Hash) && rp[:id].present?
        refs << ad[:risk_profile_id] if ad[:risk_profile_id].present?

        account_id = policy.account_id
        workspace_id = policy.workspace_id

        refs.uniq.filter_map do |ref|
          profile = resolve_risk_profile_for_dependency(ref, account_id, workspace_id)
          next unless profile

          InstanceManagement::EntityDependencyBlueprint.render_as_hash(profile)
        end
      end

      def self.resolve_risk_profile_for_dependency(ref, account_id, _workspace_id)
        s = ref.to_s
        return unless s.match?(/\A\d+\z/)

        RiskProfiles::RiskProfile.find_by(id: s.to_i, account_id: account_id)
      end
      private_class_method :resolve_risk_profile_for_dependency

      view :common do
        fields :id, :name, :description, :module_type, :policy_type, :workspace_id,
               :created_by, :updated_by, :created_at, :updated_at, :position, :active,
               :is_default, :status, :api_name
        include_view :policy_detail_fields
        association :draft_policy, blueprint: ::Policy::PolicyBlueprint, view: :draft_summary
      end

      view :list_compact do
        fields :id, :name, :description, :position
      end

      # :config_export uses the transformer for condition/action JSON; do not include :policy_detail_fields (would re-serialize and drop markers).
      view :config_export do
        fields :name, :description, :module_type, :policy_type, :position, :active,
               :is_default, :status, :api_name, :published_policy_id
        transform ChangeRiskPolicyTransformer
      end

      view :config_dependencies do
        field :dependencies do |policy, _options|
          policy_change_risk_profile_entity_dependencies(policy)
        end
        transform InstanceManagement::DependencyTransformer
      end
    end
  end
end
