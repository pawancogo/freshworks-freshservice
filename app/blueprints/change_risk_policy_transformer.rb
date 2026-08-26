# frozen_string_literal: true

require File.expand_path('../../lib/sandbox_management/change_risk_condition_export', __dir__)
require File.expand_path('../../lib/sandbox_management/change_risk_export_wiring', __dir__)

class ChangeRiskPolicyTransformer < InstanceManagementTransformer
  include ::SandboxSdk::Util
  include ::SandboxManagement::ChangeRiskConditionExport
  include ::SandboxManagement::ChangeRiskExportWiring

  attr_accessor :evaluate_on, :policy, :workspace

  def initialize(options = {})
    super
    @evaluate_on = nil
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

  def root_model(model)
    return Itil::ChangeField.category_field if model.class.eql?(Itil::SharedPicklistValue)
    return model if model.is_a?(::Itil::NestedField)

    model.respond_to?(:im_dependency_root) ? model.im_dependency_root : model
  end

  def transform(result_hash, object, _options = {})
    self.policy = object
    self.workspace = object&.workspace
    self.dependency_hash ||= {}
    result_hash.deep_symbolize_keys!

    @config_export_conditions_transformer = nil
    cd_src = read_policy_detail_hash_for_export(object, :condition_data)
    cd = (cd_src.is_a?(Hash) ? cd_src : {}).deep_dup.deep_symbolize_keys
    transform_change_risk_condition_tree_for_export!(cd)
    action_payload = transform_action_data_export(object)

    result_hash[:condition_data] = cd
    result_hash[:action_data] = action_payload

    unless dep_required
      attach_published_policy_marker!(result_hash, object)
      result_hash.delete(:published_policy_id)
    end
    normalize_policy_export_marker_field_names!(object, result_hash)

    return result_hash, dependency_hash
  end

  def construct_dependency(model, value = nil, module_type = nil, sandbox_payload_field: :condition_data)
    return if model.blank? && value.blank?
    return value if model.blank?

    root = root_model(model)
    return value if root.blank?

    mark(root, module_type, sandbox_payload_field)
  end

  def mark(root, module_type, sandbox_payload_field = :condition_data)
    return unless root

    workspace_id = marker_workspace_id_for(root)
    model_ns, entity_id = change_risk_sandbox_model_namespace_and_entity_id(root, module_type)
    fetch_sandbox_marker(policy, model_ns, module_type, entity_id, sandbox_payload_field, workspace_id, :sandbox)
  end

  private

  def marker_workspace_id_for(root)
    if root.respond_to?(:workspace_id) && root.workspace_id.present?
      root.workspace_id
    elsif policy.respond_to?(:workspace_id) && policy.workspace_id.present?
      policy.workspace_id
    else
      Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    end
  end

  def transform_change_risk_condition_tree_for_export!(node)
    walked = SandboxManagement::ChangeRiskConditionDataTree.walk!(node) do |leaf|
      export_change_risk_condition_leaf_for_config_export!(leaf)
    end
    node.replace(walked) if node.is_a?(Hash) && walked.is_a?(Hash)
    node
  end

  def read_policy_detail_hash_for_export(policy, column)
    policy_detail = policy&.policy_detail
    return {} unless policy_detail

    c = column.to_sym
    raw =
      if policy_detail.respond_to?(:read_attribute_before_type_cast)
        policy_detail.read_attribute_before_type_cast(c)
      else
        policy_detail.attributes_before_type_cast[c.to_s]
      end

    h = coerce_policy_detail_column_to_hash(raw)
    return h if h.present?

    h = coerce_from_policy_detail_casted_read(policy_detail, c)
    h.presence || {}
  end

  def coerce_from_policy_detail_casted_read(policy_detail, column)
    return {} unless %i[condition_data action_data].include?(column)

    c = column.to_s
    return {} unless policy_detail.has_attribute?(c)

    coerce_policy_detail_column_to_hash(policy_detail.read_attribute(c))
  end

  def coerce_policy_detail_column_to_hash(raw)
    return {} if raw.nil?
    return {} if raw.respond_to?(:blank?) && raw.blank?

    return raw.deep_dup if raw.is_a?(Hash)

    if raw.is_a?(String)
      stripped = raw.strip
      return {} if stripped.blank?

      parsed = JSON.parse(stripped) rescue nil
      return {} unless parsed.is_a?(Hash)

      return parsed
    end

    {}
  end

  def transform_action_data_export(object)
    raw = read_policy_detail_hash_for_export(object, :action_data)
    ad = (raw.is_a?(Hash) ? raw : {}).deep_dup.deep_symbolize_keys
    account_id = object.account_id

    sources = ad[:risk_assessment_sources]
    if sources.is_a?(Hash)
      rp = sources[:risk_profile]
      embed_change_risk_profile_export!(rp, :id, account_id) if rp.is_a?(Hash)
    end

    embed_change_risk_profile_export!(ad, :risk_profile_id, account_id)

    ad
  end

  def normalize_policy_export_marker_field_names!(policy, result_hash)
    sandbox_sources = [policy&.sandbox_data, result_hash[:sandbox_data]].compact.select { |sd| sd.is_a?(Hash) }.uniq
    sandbox_sources.each do |sd|
      markers = sd[:api_markers] || sd['api_markers']
      next unless markers.is_a?(Array)

      markers.each { |m| coerce_marker_field_names_for_policy_export!(m) }
    end
  end

  def coerce_marker_field_names_for_policy_export!(marker)
    return unless marker.is_a?(Hash)

    fn = marker[:field_names] || marker['field_names']
    return if fn.blank?

    normalized = Array(fn).map(&:to_s)
    return unless normalized == %w[data]

    marker[:field_names] = %w[condition_data action_data]
    marker.delete('field_names')
  end

  def attach_published_policy_marker!(result_hash, object)
    return unless object.draft? && object.published_policy_id.present?

    parent = Policy::Change::RiskPolicy.unscoped.find_by(id: object.published_policy_id, account_id: object.account_id)
    return if parent.blank?

    result_hash[:published_policy_marker] = construct_dependency(
      parent,
      parent.id,
      :ChangeRiskPolicyConfiguration,
      sandbox_payload_field: :data
    )
  end

  def embed_change_risk_profile_export!(attrs, id_key, account_id)
    return unless attrs.is_a?(Hash)

    raw_id = attrs[id_key]
    return if raw_id.blank?

    profile = RiskProfiles::RiskProfile.find_by(id: raw_id, account_id: account_id)
    return unless profile

    attrs[id_key] = construct_dependency(profile, raw_id, :ChangeRiskProfileConfiguration, sandbox_payload_field: :action_data)
  end
end
