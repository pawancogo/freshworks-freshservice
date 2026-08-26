# frozen_string_literal: true

require File.expand_path('../../lib/sandbox_management/change_risk_condition_export', __dir__)
require File.expand_path('../../lib/sandbox_management/change_risk_export_wiring', __dir__)

class ChangeRiskProfileTransformer < InstanceManagementTransformer
  include ::SandboxSdk::Util
  include ::InstanceManagement::BaseConditionTransformationConcern
  include ::SandboxManagement::ChangeRiskConditionExport
  include ::SandboxManagement::ChangeRiskExportWiring

  SCORE_CONDITION_LOOKUP_CLASS_MAPPER =
    ItilBusinessRule::InstanceManagement::Constants::LOOKUP_CLASS_MAPPER.merge(
      workspace_id: :Workspace,
      requester_id: :User,
      requested_parent_catalog_category: :"Catalog::Category",
      requested_parent_catalog_item: :"Catalog::Item"
    ).freeze

  attr_accessor :risk_profile, :workspace

  def transform_field_value(condition, field_value)
    if condition[:field_type].eql?('custom_multi_select_dropdown')
      fld = fields_list.detect { |f| field_column_name(f).eql?(condition[:name]) }
      fetch_picklist(fld, field_value, :display_id)
    elsif condition[:field_type].eql?('custom_dropdown') && !SCORE_CONDITION_LOOKUP_CLASS_MAPPER.key?(condition[:name].to_sym)
      fld = fields_list.detect { |f| f.name.eql?(condition[:name]) }
      fetch_picklist(fld, field_value, :value)
    else
      transform_lookup_value(condition, field_value)
    end
  end

  def transform_lookup_value(condition, field_value)
    return field_value if field_value.blank?

    field_name = (condition[:data_source] || condition[:name]).to_sym
    return field_value unless SCORE_CONDITION_LOOKUP_CLASS_MAPPER.key?(field_name)

    if field_name.eql?(:source)
      transform_source_value(field_value)
    elsif field_name.eql?(:workspace_id)
      workspace = Account.current.workspaces_from_cache_by_display_ids[field_value.to_i]
      construct_dependency(workspace, field_value, :WorkspaceConfiguration)
    else
      model_class = ActiveRecord::Base.const_get(SCORE_CONDITION_LOOKUP_CLASS_MAPPER[field_name].to_s)
      model = model_class.find_by(id: field_value)
      construct_dependency(model, field_value, model_class.new.safe_send(:configuration_name))
    end
  end

  def transform_status_value(field_value)
    workspace = change_risk_sandbox_workspace
    raw = field_value.to_s
    list = Array(workspace&.change_status_values_from_cache)
    status = detect_change_status_row(list, raw)
    value_for_marker = status.present? ? status.id : field_value
    construct_dependency(status, value_for_marker, :ChangeFieldStatusConfiguration)
  end

  def add_sandbox_marker(model_obj, configuration_type, field: nil)
    return unless model_obj

    construct_dependency(model_obj, model_obj.try(:id), configuration_type)
  end

  def transform(result_hash, object, _options = {})
    @config_export_conditions_transformer = nil
    self.risk_profile = object
    self.workspace = object&.workspace
    self.evaluate_on = :change
    self.dependency_hash ||= {}
    source_sc = result_hash[:score_conditions].presence || object.try(:score_conditions)
    sc = source_sc.deep_dup.deep_symbolize_keys
    transform_score_conditions_structure(sc)
    rekey_profile_score_condition_container_keys!(sc, result_hash)
    unless dep_required
      result_hash[:score_conditions] = sc
      attach_published_profile_marker!(result_hash, object) if object.present?
      result_hash.delete(:published_risk_profile_id)
      normalize_profile_export_marker_field_names!(object, result_hash)
    end

    return result_hash, dependency_hash
  end

  def root_model(model)
    return model if model.is_a?(::Itil::NestedField)

    super
  end

  def construct_dependency(model, value = nil, module_type = nil, sandbox_payload_field: :score_conditions)
    return if model.blank? && value.blank?
    return value if model.blank?

    root = root_model(model)
    return value if root.blank?

    mark(root, module_type, sandbox_payload_field)
  end

  def mark(root, module_type, sandbox_payload_field = :score_conditions)
    return unless root

    workspace_id = marker_workspace_id_for(root)
    model_ns, entity_id = change_risk_sandbox_model_namespace_and_entity_id(root, module_type)
    fetch_sandbox_marker(risk_profile, model_ns, module_type, entity_id, sandbox_payload_field, workspace_id, :sandbox)
  end

  private

  def score_condition_picklist_field_value(condition, field_value, field)
    if condition[:field_type].eql?('custom_multi_select_dropdown')
      fetch_picklist(field, field_value, :display_id)
    else
      fetch_picklist(field, field_value, :value)
    end
  end

  def marker_workspace_id_for(root)
    if root.respond_to?(:workspace_id) && root.workspace_id.present?
      root.workspace_id
    elsif risk_profile.respond_to?(:workspace_id) && risk_profile.workspace_id.present?
      risk_profile.workspace_id
    else
      Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    end
  end

  def transform_score_conditions_structure(score_conditions)
    return if score_conditions.blank?

    fc = score_conditions[:field_conditions]
    return if fc.blank? || !fc.is_a?(Hash)

    fc.each_value { |entry| transform_condition_groups_for_entry(entry) }
  end

  def rekey_profile_score_condition_container_keys!(score_conditions, result_hash)
    rekey_field_conditions_hash_keys_to_match_leaves!(score_conditions)
    rekey_config_weightage_distribution_keys_to_match_fields!(result_hash)
  end

  def rekey_field_conditions_hash_keys_to_match_leaves!(score_conditions)
    fc = score_conditions[:field_conditions]
    return unless fc.is_a?(Hash) && fc.any?

    new_fc = {}
    fc.each do |old_key, entry|
      new_key = canonical_key_for_field_conditions_block(old_key, entry)
      new_key = coalesce_rekey(new_key, old_key)
      storage_key = new_key
      storage_key = coalesce_rekey(old_key, old_key) if new_fc.key?(storage_key) && storage_key.to_s != old_key.to_s
      new_fc[storage_key] = entry
    end
    score_conditions[:field_conditions] = new_fc
  end

  def rekey_config_weightage_distribution_keys_to_match_fields!(result_hash)
    cfg = read_config_hash(result_hash)
    return unless cfg

    wd = read_weightage_distribution(cfg)
    return unless wd

    new_wd = rekey_weightage_distribution(wd)
    write_weightage_distribution!(result_hash, cfg, new_wd)
  end

  def coalesce_rekey(new_name, old_key)
    return old_key if new_name.to_s == old_key.to_s
    return new_name.to_sym if old_key.is_a?(Symbol)

    new_name.to_s
  end

  def canonical_key_for_field_conditions_block(old_key, entry)
    name = first_exported_condition_name_in_entry(entry)
    return name if name.present?

    field = find_field_by_export_name(old_key.to_s)
    return field.name if field

    old_key.to_s
  end

  def first_exported_condition_name_in_entry(entry)
    return nil unless entry.is_a?(Hash)

    each_condition_hash_in_entry(entry) do |condition|
      name = condition[:name]
      return name.to_s if name.present?
    end

    nil
  end

  def each_condition_hash_in_entry(entry)
    sym = entry.deep_symbolize_keys
    groups = sym[:condition_groups] || []
    return unless groups.is_a?(Array)

    groups.each do |group|
      next unless group.is_a?(Hash)

      conds = group.deep_symbolize_keys[:conditions] || []
      next unless conds.is_a?(Array)

      conds.each do |condition|
        next unless condition.is_a?(Hash)

        yield(condition.deep_symbolize_keys)
      end
    end
  end

  def read_config_hash(result_hash)
    cfg = result_hash[:config] || result_hash['config']
    cfg.is_a?(Hash) ? cfg : nil
  end

  def read_weightage_distribution(cfg)
    wd = cfg[:weightage_distribution] || cfg['weightage_distribution']
    (wd.is_a?(Hash) && wd.any?) ? wd : nil
  end

  def rekey_weightage_distribution(weightage_distribution)
    weightage_distribution.each_with_object({}) do |(old_key, value), out|
      out[rekey_weightage_distribution_key(old_key)] = value
    end
  end

  def rekey_weightage_distribution_key(old_key)
    field = find_field_by_export_name(old_key.to_s)
    resolved =
      if field.blank?
        old_key
      elsif field.try(:default_field?)
        field.name
      elsif risk_profile.present?
        field_api_name(field.name, change_risk_evaluate_on_to_sym(:change))
      else
        field.name
      end
    return old_key if resolved.to_s == old_key.to_s

    coalesce_rekey(resolved, old_key)
  end

  def write_weightage_distribution!(result_hash, cfg, new_wd)
    out = cfg.deep_dup
    if out.key?('weightage_distribution') && !out.key?(:weightage_distribution)
      out['weightage_distribution'] = new_wd
    else
      out[:weightage_distribution] = new_wd
      unless out.is_a?(ActiveSupport::HashWithIndifferentAccess)
        out.delete('weightage_distribution') if out.key?('weightage_distribution')
      end
    end

    result_hash[:config] = out
    result_hash.delete('config') if result_hash.key?('config')
  end

  def transform_condition_groups_for_entry(entry)
    groups = entry[:condition_groups] || []
    return unless groups.is_a?(Array)

    groups.each { |group| transform_conditions_in_group(group) }
  end

  def transform_conditions_in_group(group)
    conds = group[:conditions] || []
    return unless conds.is_a?(Array)

    conds.each { |c| transform_single_score_condition(c) if c.is_a?(Hash) }
  end

  def transform_single_score_condition(condition)
    condition.deep_symbolize_keys!
    export_change_risk_condition_leaf_for_config_export!(condition)
  end

  def normalize_profile_export_marker_field_names!(profile, result_hash)
    sandbox_sources = [profile&.sandbox_data, result_hash[:sandbox_data]].compact.select { |sd| sd.is_a?(Hash) }.uniq
    sandbox_sources.each do |sd|
      markers = sd[:api_markers] || sd['api_markers']
      next unless markers.is_a?(Array)

      markers.each { |m| coerce_marker_field_names_to_score_conditions!(m) }
      next unless profile_export_has_weightage_distribution?(result_hash)

      markers.each { |m| merge_config_into_change_risk_marker_field_names!(m) }
    end
  end

  def coerce_marker_field_names_to_score_conditions!(marker)
    return unless marker.is_a?(Hash)

    fn = marker[:field_names] || marker['field_names']
    return if fn.blank?

    normalized = Array(fn).map(&:to_s)
    return unless normalized == %w[data]

    marker[:field_names] = %w[score_conditions]
    marker.delete('field_names')
  end

  # InstanceManagement::Modules::Utils::MarkerProcessor replaces api_marker placeholders only under
  # model_data keys listed in marker[:field_names]. Change-risk weights live under `config`, so any
  # marker that already targets score_conditions for a change-field entity must also list `config`.
  def profile_export_has_weightage_distribution?(result_hash)
    return false unless result_hash.is_a?(Hash)

    cfg = result_hash[:config] || result_hash['config']
    return false unless cfg.is_a?(Hash)

    wd = cfg[:weightage_distribution] || cfg['weightage_distribution']
    wd.is_a?(Hash) && wd.any?
  end

  def merge_config_into_change_risk_marker_field_names!(marker)
    return unless marker.is_a?(Hash)
    return unless change_risk_marker_should_include_config_weightage?(marker)

    fn = Array(marker[:field_names] || marker['field_names']).map(&:to_s)
    return if fn.blank? || fn.include?('config')

    merged = (fn + ['config']).uniq
    marker[:field_names] = merged
    marker['field_names'] = merged
  end

  def change_risk_marker_should_include_config_weightage?(marker)
    m = marker.respond_to?(:deep_symbolize_keys) ? marker.deep_symbolize_keys : marker
    fn = Array(m[:field_names]).map(&:to_s)
    return false unless fn.include?('score_conditions')

    change_risk_marker_model_targets_change_fields?(m)
  end

  def change_risk_marker_model_targets_change_fields?(marker_hash)
    cfg = marker_hash[:model_config].to_s
    ns = marker_hash[:model_namespace].to_s
    cfg == 'ChangeFieldConfiguration' || ns == 'Itil::ChangeField' ||
      cfg == 'ChangeAnalysisFieldConfiguration' || ns == 'Itil::ChangeAnalysisField' ||
      ns == 'Itil::NestedField' ||
      cfg == 'ChangePicklistConfiguration'
  end

  def attach_published_profile_marker!(result_hash, object)
    return unless object.draft? && object.published_risk_profile_id.present?

    parent = RiskProfiles::RiskProfile.find_by(id: object.published_risk_profile_id, account_id: object.account_id)
    return if parent.blank?

    result_hash[:published_profile_marker] = construct_dependency(
      parent,
      parent.id,
      :ChangeRiskProfileConfiguration,
      sandbox_payload_field: :data
    )
  end

  def dropdown_picklist_condition?(condition)
    case condition[:field_type]
    when 'custom_multi_select_dropdown' then true
    when 'custom_dropdown' then !SCORE_CONDITION_LOOKUP_CLASS_MAPPER.key?(condition[:name].to_sym)
    else false
    end
  end

  def field_for_dropdown_condition(condition)
    if condition[:field_type].eql?('custom_multi_select_dropdown')
      fields_list.detect { |f| field_column_name(f).eql?(condition[:name]) }
    else
      fields_list.detect { |f| f.name.eql?(condition[:name]) }
    end
  end

  def nested_picklist_match_key(condition)
    condition[:field_type].eql?('custom_multi_select_dropdown') ? :display_id : :value
  end
end
