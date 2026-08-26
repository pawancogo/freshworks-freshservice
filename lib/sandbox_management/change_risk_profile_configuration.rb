# frozen_string_literal: true

require_relative 'change_risk_base_configuration'

module SandboxManagement
  class ChangeRiskProfileConfiguration < ::SandboxManagement::ChangeRiskBaseConfiguration
    def scoper
      Workspace.current.change_risk_profiles.where(deleted: false).order(:id)
    end

    def export
      RiskProfiles::RiskProfileBlueprint.render_as_hash(model, view: :config_export)
    end

    def pre_import_hook(model_data)
      model_hash = symbolize_import_payload(model_data)
      transform_change_risk_profile_for_sandbox_import!(model_hash)
      finalize_change_risk_profile_import_payload!(model_hash)
      prepare_import_model!(model_hash)
    end

    def find_model_instance(_model_class, config, workspace_id)
      Account.current.risk_profiles.find_by(
        workspace_id: workspace_id,
        module_type: RiskProfiles::RiskProfile.module_types[:change],
        api_name: config.entity_api_name
      )
    end

    private

    def transform_change_risk_profile_for_sandbox_import!(model_hash)
      apply_sandbox_marker_id_remaps!(model_hash)
      # Rewrite weightage_distribution keys as soon as change-field markers exist so keys match
      # destination field ids (values are scoring weights — arbitrary numbers, not field ids).
      remap_weightage_distribution_keys_after_change_field_markers!(model_hash)
      transform_change_risk_profile_score_conditions_sandbox_ids!(model_hash)
      resolve_score_conditions!(model_hash)
      align_risk_profile_hash_with_workspace_field_names!(model_hash)
      resolve_published_profile_link!(model_hash)
      model_hash
    end

    def finalize_change_risk_profile_import_payload!(model_hash)
      model_hash.delete(:position)
      %i[id created_at updated_at workspace_id associated_policy_count].each { |k| model_hash.delete(k) }
      model_hash
    end

    def prepare_import_model!(model_hash)
      self.model = adopt_existing_draft_sibling_if_needed(model_hash) || model
      model.api_name = model_hash[:api_name] if model_hash[:api_name].present?

      payload = model_hash.slice(
        :name, :description, :module_type, :status, :config, :score_conditions,
        :published_risk_profile_id, :api_name
      )
      model.assign_attributes(payload)
      model.account_id = Account.current.id
      model.workspace_id = Workspace.current.display_id

      RiskProfiles::RiskProfile.transaction { evict_conflicting_draft_siblings! }
      payload
    end

    def adopt_existing_draft_sibling_if_needed(model_hash)
      return model if model.persisted?
      return unless draft_status?(model_hash[:status])

      parent_id = model_hash[:published_risk_profile_id]
      return if parent_id.blank?

      scoper.unscope(:order).find_by(status: :draft, published_risk_profile_id: parent_id)
    end

    def evict_conflicting_draft_siblings!
      return unless model.draft? && model.published_risk_profile_id.present?

      siblings_scope = Account.current.risk_profiles
                              .where(workspace_id: model.workspace_id, published_risk_profile_id: model.published_risk_profile_id, status: :draft)
      siblings_scope = siblings_scope.where.not(id: model.id) if model.persisted?
      siblings_scope.each(&:destroy)
    end

    def draft_status?(status_value)
      status_value.to_s == 'draft' ||
        status_value == RiskProfiles::Public::Constants::RISK_PROFILE_STATUS[:draft] ||
        status_value == :draft
    end

    def resolve_published_profile_link!(model_hash)
      if model_hash[:published_risk_profile_id].present?
        model_hash[:published_risk_profile_id] = remapped_risk_profile_foreign_key(model_hash[:published_risk_profile_id])
        strip_published_profile_marker_keys!(model_hash)
        return model_hash
      end

      return model_hash unless published_profile_marker_payload?(model_hash)

      published_ref = take_published_profile_marker_ref!(model_hash)
      return model_hash.tap { |h| h[:published_risk_profile_id] = nil } if published_ref.blank?

      model_hash.delete(:published_risk_profile_id)
      if published_ref.present?
        sid = Integer(published_ref.to_s, 10, exception: false)
        model_hash[:published_risk_profile_id] =
          sid ? remapped_risk_profile_foreign_key(sid) : nil
      end
      model_hash
    end

    def strip_published_profile_marker_keys!(payload)
      %i[published_profile_marker published_profile_api_name].each { |key| payload.delete(key) }
      %w[published_profile_marker published_profile_api_name].each { |key| payload.delete(key) }
    end

    def published_profile_marker_payload?(payload)
      payload.key?(:published_profile_marker) || payload.key?(:published_profile_api_name) ||
        payload.key?('published_profile_marker') || payload.key?('published_profile_api_name')
    end

    def take_published_profile_marker_ref!(payload)
      payload.delete(:published_profile_marker) || payload.delete(:published_profile_api_name) ||
        payload.delete('published_profile_marker') || payload.delete('published_profile_api_name')
    end

    def resolve_score_conditions!(model_hash)
      sc = model_hash[:score_conditions]
      return if sc.blank?

      sc = sc.deep_dup.deep_symbolize_keys
      fc = sc[:field_conditions]
      return model_hash if fc.blank? || !fc.is_a?(Hash)

      fc.each_value { |entry| resolve_condition_groups_for_entry!(entry) }

      model_hash[:score_conditions] = sc
      model_hash
    end

    def resolve_condition_groups_for_entry!(entry)
      groups = entry[:condition_groups] || entry['condition_groups']
      return unless groups.is_a?(Array)

      groups.each { |group| resolve_conditions_in_group!(group) }
    end

    def resolve_conditions_in_group!(group)
      conds = group[:conditions] || group['conditions']
      return unless conds.is_a?(Array)

      conds.each { |c| resolve_single_score_condition!(c) if c.is_a?(Hash) }
    end

    def resolve_single_score_condition!(condition)
      resolve_change_risk_leaf_condition!(condition)
    end

    def align_risk_profile_hash_with_workspace_field_names!(model_hash)
      w = workspace_for_risk_profile_import_field_alignment(model_hash)
      return model_hash if w.blank?

      h = (model_hash.respond_to?(:to_unsafe_h) ? model_hash.to_unsafe_h : model_hash.to_h).deep_dup.deep_stringify_keys
      @risk_profile_field_conditions_key_rename_map = {}

      h['score_conditions'] = normalize_risk_profile_import_score_conditions(h['score_conditions'], w) if h['score_conditions'].present?
      if h['config'].present?
        h['config'] = normalize_risk_profile_import_config(h['config'], w)
        reconcile_weightage_distribution_keys_to_field_conditions!(h, w)
      end

      out = h.deep_symbolize_keys
      model_hash.replace(out)
      model_hash
    end

    def workspace_for_risk_profile_import_field_alignment(model_hash)
      raw = model_hash[:workspace_id].presence || model_hash['workspace_id'].presence
      if raw.present?
        Account.current.workspaces_from_cache_by_display_ids[raw.to_i].presence || Workspace.current
      else
        Workspace.current
      end
    end

    def normalize_risk_profile_import_score_conditions(raw, workspace)
      sc = stringify_risk_profile_import_fragment(raw)
      fc = sc['field_conditions']
      return sc unless fc.is_a?(Hash) && fc.any?

      id_to_field = (workspace.change_fields_with_planning || []).index_by(&:id)
      new_fc, rename_map = rekey_risk_profile_field_conditions_to_names!(fc, id_to_field)
      @risk_profile_field_conditions_key_rename_map = rename_map
      sc['field_conditions'] = new_fc
      sc
    end

    def each_risk_profile_score_condition_leaf(field_conditions)
      field_conditions.each_value do |entry|
        next unless entry.is_a?(Hash)
        (entry['condition_groups'] || []).each do |group|
          next unless group.is_a?(Hash)
          (group['conditions'] || []).each do |c|
            yield c if c.is_a?(Hash)
          end
        end
      end
    end

    def normalize_risk_profile_import_config(raw, workspace)
      cfg = stringify_risk_profile_import_fragment(raw)
      wd = cfg['weightage_distribution']
      return cfg unless wd.is_a?(Hash) && wd.any?

      map = change_field_id_source_to_target || {}
      id_to_field = (workspace.change_fields_with_planning || []).index_by(&:id)
      wd = rekey_weightage_distribution_from_field_conditions!(wd)
      new_wd = {}
      wd.each do |k, v|
        # v = weight for this field bucket (any positive number), unchanged across sandbox.
        remapped_key = remap_weightage_distribution_key_with_change_field_marker_map(map, k.to_s)
        resolved = risk_profile_weightage_key_to_field_name(remapped_key, id_to_field)
        new_wd[resolved.to_s] = v
      end
      cfg['weightage_distribution'] = new_wd.any? ? new_wd : wd
      cfg
    end

    def reconcile_weightage_distribution_keys_to_field_conditions!(payload, workspace)
      field_conditions, weightage = score_conditions_and_weightage_for_reconcile(payload)
      return unless field_conditions.is_a?(Hash) && field_conditions.any? && weightage.is_a?(Hash) && weightage.any?

      fc_keys = field_conditions.keys.map(&:to_s)
      map = change_field_id_source_to_target || {}
      id_to_field = (workspace.change_fields_with_planning || []).index_by(&:id)

      new_wd = {}
      weightage.each do |orig_key, val|
        reconcile_one_weightage_distribution_key!(new_wd, fc_keys, map, id_to_field, orig_key, val)
      end
      payload['config']['weightage_distribution'] = new_wd
    end

    def score_conditions_and_weightage_for_reconcile(payload)
      fc = payload['score_conditions'].is_a?(Hash) ? payload['score_conditions']['field_conditions'] : nil
      wd = payload['config'].is_a?(Hash) ? payload['config']['weightage_distribution'] : nil
      [fc, wd]
    end

    def reconcile_one_weightage_distribution_key!(new_wd, fc_keys, map, id_to_field, orig_key, val)
      key_str = orig_key.to_s
      if fc_keys.include?(key_str)
        new_wd[key_str] = val
        return
      end

      remapped = remap_weightage_distribution_key_with_change_field_marker_map(map, key_str)
      resolved = risk_profile_weightage_key_to_field_name(remapped, id_to_field).to_s
      sync_key = [resolved, remapped.to_s, key_str].uniq.find { |candidate| fc_keys.include?(candidate) }
      new_wd[sync_key || key_str] = val
    end

    def remap_weightage_distribution_keys_after_change_field_markers!(model_hash)
      cfg = model_hash[:config] || model_hash['config']
      return model_hash unless cfg.is_a?(Hash)

      wd = cfg[:weightage_distribution] || cfg['weightage_distribution']
      return model_hash unless wd.is_a?(Hash) && wd.any?

      map = change_field_id_source_to_target || {}
      return model_hash if map.blank?

      new_wd = build_remapped_weightage_distribution(wd, map)
      assign_weightage_distribution_to_config_keys!(cfg, new_wd)
      sync_config_keys_on_model_hash!(model_hash, cfg)
      model_hash
    end

    def build_remapped_weightage_distribution(weightage_dist, map)
      weightage_dist.each_with_object({}) do |(key, value), acc|
        new_key = remap_weightage_distribution_key_with_change_field_marker_map(map, key.to_s)
        acc[new_key] = value
      end
    end

    def assign_weightage_distribution_to_config_keys!(cfg, new_wd)
      cfg[:weightage_distribution] = new_wd
      cfg['weightage_distribution'] = new_wd
    end

    def sync_config_keys_on_model_hash!(model_hash, cfg)
      model_hash[:config] = cfg if model_hash.key?(:config)
      model_hash['config'] = cfg if model_hash.key?('config')
    end

    def rekey_weightage_distribution_from_field_conditions!(weightage)
      rename_map = @risk_profile_field_conditions_key_rename_map
      return weightage unless rename_map.is_a?(Hash) && rename_map.any?

      weightage.each_with_object({}) do |(old_key, val), out|
        new_key = rename_map[old_key.to_s].presence || old_key.to_s
        out[new_key] = val
      end
    end

    def change_field_marker_target_for(map, src_id)
      return nil if map.blank?

      i = src_id.is_a?(Integer) ? src_id : Integer(src_id.to_s, 10, exception: false)
      return nil if i.nil?

      map[i] || map[i.to_s] || map[String(i)]
    end

    def remap_weightage_distribution_key_with_change_field_marker_map(map, key_str)
      return key_str if map.blank?

      parts = key_str.split('_')
      if parts.size == 1
        src = Integer(parts.first, 10, exception: false)
        unless src.nil?
          tgt = change_field_marker_target_for(map, src)
          return tgt.to_s if tgt.present?
        end
        return key_str
      end

      return key_str if parts.size < 2

      last = parts.last
      src = Integer(last, 10, exception: false)
      return key_str if src.nil?
      tgt = change_field_marker_target_for(map, src)
      return key_str if tgt.blank?

      (parts[0..-2] + [tgt.to_s]).join('_')
    end

    def risk_profile_weightage_key_to_field_name(weight_key, id_to_field)
      str = weight_key.to_s
      int_id = Integer(str, 10, exception: false)
      unless int_id.nil?
        field = id_to_field[int_id]
        return field.name if field

        return str
      end

      field = id_to_field.values.find { |ff| [ff.name.to_s, ff.try(:column_name).to_s].include?(str) }
      field ? field.name : str
    end

    def stringify_risk_profile_import_fragment(raw)
      parsed = raw.is_a?(String) ? (JSON.parse(raw) rescue {}) : (raw || {})
      parsed.deep_stringify_keys
    end

    def rekey_risk_profile_field_conditions_to_names!(field_conditions, id_to_field)
      new_fc = {}
      rename_map = {}
      field_conditions.each do |old_key, entry|
        canonical = first_risk_profile_leaf_name_from_entry(entry)
        if canonical.blank?
          oid = Integer(old_key.to_s, 10, exception: false)
          unless oid.nil?
            f = id_to_field[oid]
            canonical = f&.name
          end
        end
        nk = (canonical.presence || old_key).to_s
        new_fc[nk] = entry
        rename_map[old_key.to_s] = nk
      end
      [new_fc, rename_map]
    end

    def first_risk_profile_leaf_name_from_entry(entry)
      return nil unless entry.is_a?(Hash)
      e = entry.deep_stringify_keys
      (e['condition_groups'] || []).each do |group|
        next unless group.is_a?(Hash)
        (group['conditions'] || []).each do |c|
          next unless c.is_a?(Hash)
          n = c['name']
          return n.to_s if n.present?
        end
      end
      nil
    end
  end
end
