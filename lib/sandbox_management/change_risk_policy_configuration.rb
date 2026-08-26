# frozen_string_literal: true

require_relative 'change_risk_base_configuration'

module SandboxManagement
  class ChangeRiskPolicyConfiguration < ::SandboxManagement::ChangeRiskBaseConfiguration
    attr_accessor :risk_policy_id_source_to_target

    def scoper
      Workspace.current.change_risk_policies.not_deleted.includes(:policy_detail).order(:id)
    end

    def export
      Policy::Change::RiskPolicyBlueprint.render_as_hash(model, view: :config_export)
    end

    def pre_import_hook(model_data)
      model_hash = symbolize_import_payload(model_data)
      transform_change_risk_policy_for_sandbox_import!(model_hash)
      finalize_change_risk_policy_import_payload!(model_hash)
      prepare_import_model!(model_hash)
    end

    def find_model_instance(_model_class, config, workspace_id)
      Account.current.change_risk_policies
        .includes(:policy_detail)
        .find_by(workspace_id: workspace_id, api_name: config.entity_api_name)
    end

    private

    def apply_sandbox_marker_id_remaps!(model_hash)
      self.risk_policy_id_source_to_target = {}
      super
    end

    def sandbox_marker_entity_kind(marker)
      config = marker[:model_config].to_s
      namespace = marker[:model_namespace].to_s
      return :risk_policy if config == 'ChangeRiskPolicyConfiguration' || namespace == 'Policy::Change::RiskPolicy'

      super
    end

    def record_sandbox_id_remap_for_entity_kind!(kind, source_id, target_id)
      return risk_policy_id_source_to_target[source_id] = target_id if kind == :risk_policy

      super
    end

    def sandbox_remap_map_for(kind)
      return risk_policy_id_source_to_target if kind == :risk_policy

      super
    end

    def remapped_risk_policy_foreign_key(value)
      return value if value.nil? || (value.respond_to?(:blank?) && value.blank?)

      (risk_policy_id_source_to_target || {}).fetch(value.to_i, value)
    end

    def transform_change_risk_policy_for_sandbox_import!(model_hash)
      apply_sandbox_marker_id_remaps!(model_hash)
      remap_condition_data_ids_for_sandbox!(model_hash)
      resolve_policy_conditions!(model_hash)
      resolve_action_data_references!(model_hash)
      resolve_published_policy_link!(model_hash)
      model_hash
    end

    def finalize_change_risk_policy_import_payload!(model_hash)
      model_hash.delete(:position)
      %i[id created_at updated_at workspace_id created_by updated_by draft_policy].each { |k| model_hash.delete(k) }
      model_hash
    end

    def prepare_import_model!(model_hash)
      self.model = adopt_existing_draft_sibling_if_needed(model_hash) || model
      model.api_name = model_hash[:api_name] if model_hash[:api_name].present?

      payload = model_hash.slice(
        :name, :description, :active, :is_default, :status, :deleted,
        :module_type, :policy_type, :published_policy_id,
        :condition_data, :action_data, :api_name
      )
      model.assign_attributes(payload)
      model.account_id = Account.current.id
      model.workspace_id = Workspace.current.display_id
      model.module_type ||= :change
      model.policy_type ||= :risk_policy
      model.status ||= :published
      model.build_policy_detail(account_id: Account.current.id) if model.policy_detail.blank?

      Policy::Change::RiskPolicy.transaction { evict_conflicting_draft_siblings! }
      payload
    end

    def adopt_existing_draft_sibling_if_needed(model_hash)
      return model if model.persisted?
      return unless draft_status?(model_hash[:status])

      parent_id = model_hash[:published_policy_id]
      return if parent_id.blank?

      scoper.unscope(:order).find_by(status: :draft, published_policy_id: parent_id)
    end

    def evict_conflicting_draft_siblings!
      return unless model.draft? && model.published_policy_id.present?

      siblings_scope = Account.current.change_risk_policies
                              .where(workspace_id: model.workspace_id, published_policy_id: model.published_policy_id, status: :draft)
      siblings_scope = siblings_scope.where.not(id: model.id) if model.persisted?
      siblings_scope.each(&:destroy)
    end

    def draft_status?(status_value)
      status_value.to_s == 'draft' ||
        status_value == Policy::Constants::STATUS[:draft] ||
        status_value == :draft
    end

    def resolve_published_policy_link!(model_hash)
      if model_hash[:published_policy_id].present?
        model_hash[:published_policy_id] = remapped_risk_policy_foreign_key(model_hash[:published_policy_id])
        strip_published_policy_marker_keys!(model_hash)
        return model_hash
      end

      return model_hash unless published_policy_marker_payload?(model_hash)

      published_ref = take_published_policy_marker_ref!(model_hash)
      return model_hash.tap { |h| h[:published_policy_id] = nil } if published_ref.blank?

      sid = Integer(published_ref.to_s, 10, exception: false)
      model_hash[:published_policy_id] = sid ? remapped_risk_policy_foreign_key(sid) : nil
      model_hash
    end

    def strip_published_policy_marker_keys!(payload)
      %i[published_policy_marker published_policy_api_name].each { |key| payload.delete(key) }
      %w[published_policy_marker published_policy_api_name].each { |key| payload.delete(key) }
    end

    def published_policy_marker_payload?(payload)
      payload.key?(:published_policy_marker) || payload.key?(:published_policy_api_name) ||
        payload.key?('published_policy_marker') || payload.key?('published_policy_api_name')
    end

    def take_published_policy_marker_ref!(payload)
      payload.delete(:published_policy_marker) || payload.delete(:published_policy_api_name) ||
        payload.delete('published_policy_marker') || payload.delete('published_policy_api_name')
    end

    def resolve_policy_conditions!(model_hash)
      cd = model_hash[:condition_data]
      return if cd.blank?

      model_hash[:condition_data] = resolve_change_risk_condition_tree!(cd.deep_dup)
    end

    def resolve_action_data_references!(model_hash)
      ad = model_hash[:action_data]
      return if ad.blank?

      ad = ad.deep_dup.deep_symbolize_keys
      sources = ad[:risk_assessment_sources]
      if sources.is_a?(Hash)
        rp = sources[:risk_profile]
        rp[:id] = remapped_risk_profile_foreign_key(rp[:id]) if rp.is_a?(Hash)
      end

      model_hash[:action_data] = ad
    end

    def remap_condition_data_ids_for_sandbox!(model_hash)
      cd = model_hash[:condition_data]
      return model_hash if cd.blank?

      model_hash[:condition_data] = remap_condition_tree_for_sandbox!(cd.deep_dup)
      model_hash
    end

    def remap_condition_tree_for_sandbox!(node)
      ChangeRiskConditionDataTree.walk!(node) { |leaf| remap_condition_leaf_for_sandbox!(leaf) }
    end
  end
end
