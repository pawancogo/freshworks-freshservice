# frozen_string_literal: true

require_relative 'change_risk_condition_data_tree'
require_relative 'change_risk_condition_export'
require_relative 'change_risk_export_wiring'
require 'itil_business_rule/services/instance_management/config_import/value_resolver'
require 'itil_business_rule/services/instance_management/config_import/change_risk_sandbox_conditions_resolver'

# rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming -- groups multiple SandboxManagement::ChangeRisk* in one lib file
module SandboxManagement
  class ChangeRiskBaseConfiguration < ::SandboxManagement::Configuration
    include SandboxManagement::ChangeRiskConditionExport
    include SandboxManagement::ChangeRiskExportWiring

    attr_accessor :evaluate_on, :unresoved_dependencies

    attr_accessor :risk_profile_id_source_to_target
    attr_accessor :group_id_source_to_target
    attr_accessor :department_id_source_to_target
    attr_accessor :user_id_source_to_target
    attr_accessor :change_field_id_source_to_target
    attr_accessor :business_object_id_source_to_target
    attr_accessor :change_status_value_id_source_to_target
    attr_accessor :picklist_value_id_source_to_target

    CONDITION_FIELD_SANDBOX_REMAP = {
      'group_id' => :group,
      'department_id' => :department,
      # Default change field name in fixtures / legacy condition payloads (value is user id).
      'requester' => :user,
      'requester_id' => :user,
      'requester_email' => :user,
      'responder_id' => :user,
      'owner_id' => :user,
      'agent_id' => :user,
      'user_id' => :user,
      'default_risk' => :risk_profile,
      'risk_profile_id' => :risk_profile,
      'status' => :change_status_value
    }.freeze

    def selective_sync?
      InstanceManagement::ConfigSet.operation_contexts[:selective_sync].eql?(operation_context)
    end

    def resolve_change_risk_leaf_condition!(condition)
      ChangeRiskSandboxConditionsImport.new(self).call(condition)
    end

    protected

    def symbolize_import_payload(model_data)
      model_data.respond_to?(:to_unsafe_h) ? model_data.to_unsafe_h.deep_symbolize_keys : model_data.deep_symbolize_keys
    end

    def apply_sandbox_marker_id_remaps!(model_hash)
      self.risk_profile_id_source_to_target = {}
      self.group_id_source_to_target = {}
      self.department_id_source_to_target = {}
      self.user_id_source_to_target = {}
      self.change_field_id_source_to_target = {}
      self.business_object_id_source_to_target = {}
      self.change_status_value_id_source_to_target = {}
      self.picklist_value_id_source_to_target = {}
      sd = model_hash[:sandbox_data]
      unless sd.is_a?(Hash)
        model_hash.delete(:sandbox_data)
        return model_hash
      end

      Array(sd[:api_markers]).each { |raw| apply_one_sandbox_api_marker_remap!(raw) }

      model_hash.delete(:sandbox_data)
      model_hash
    end

    def apply_one_sandbox_api_marker_remap!(raw)
      m = raw.respond_to?(:deep_symbolize_keys) ? raw.deep_symbolize_keys : raw
      return unless m[:marker_resolved]

      src = m[:source_value]
      tgt = m[:target_value]
      return if src.blank? || tgt.blank?

      kind = sandbox_marker_entity_kind(m)
      return if kind.nil?

      record_sandbox_id_remap_for_entity_kind!(kind, src.to_i, tgt.to_i)
    end

    def record_sandbox_id_remap_for_entity_kind!(kind, source_id, target_id)
      case kind
      when :risk_profile then risk_profile_id_source_to_target[source_id] = target_id
      when :group then group_id_source_to_target[source_id] = target_id
      when :department then department_id_source_to_target[source_id] = target_id
      when :user then user_id_source_to_target[source_id] = target_id
      when :change_field then change_field_id_source_to_target[source_id] = target_id
      when :business_object then business_object_id_source_to_target[source_id] = target_id
      when :change_status_value then change_status_value_id_source_to_target[source_id] = target_id
      when :picklist_value then picklist_value_id_source_to_target[source_id] = target_id
      end
    end

    def sandbox_marker_entity_kind(marker)
      config = marker[:model_config].to_s
      namespace = marker[:model_namespace].to_s
      return :risk_profile if risk_profile_sandbox_entity?(config, namespace)
      return :group if group_sandbox_entity?(config, namespace)
      return :department if department_sandbox_entity?(config, namespace)
      return :user if user_sandbox_entity?(config, namespace)
      return :change_field if change_field_sandbox_marker?(config, namespace)
      return :business_object if business_object_sandbox_entity?(config, namespace)
      return :change_status_value if change_status_sandbox_entity?(config, namespace)
      return :picklist_value if picklist_value_sandbox_entity?(config, namespace)

      nil
    end

    def risk_profile_sandbox_entity?(config, namespace)
      config == 'ChangeRiskProfileConfiguration' || namespace == 'RiskProfiles::RiskProfile'
    end

    def group_sandbox_entity?(config, namespace)
      config == 'AgentGroupConfiguration' || namespace == 'AgentGroup'
    end

    def department_sandbox_entity?(config, namespace)
      config == 'DepartmentConfiguration' || namespace == 'Itil::Department'
    end

    def user_sandbox_entity?(config, namespace)
      config == 'UserConfiguration' || namespace == 'User'
    end

    def business_object_sandbox_entity?(config, namespace)
      config == 'BusinessObjectConfiguration' || namespace == 'Itil::BusinessObject'
    end

    def change_status_sandbox_entity?(config, _namespace)
      config == 'ChangeFieldStatusConfiguration'
    end

    def picklist_value_sandbox_entity?(config, namespace)
      config == 'ChangePicklistConfiguration' ||
        config == 'ItilSharedPicklistConfiguration' ||
        namespace == 'Itil::PicklistValue' ||
        namespace == 'Itil::SharedPicklistValue'
    end

    def change_field_sandbox_marker?(config, namespace)
      config == 'ChangeFieldConfiguration' || namespace == 'Itil::ChangeField' ||
        config == 'ChangeAnalysisFieldConfiguration' || namespace == 'Itil::ChangeAnalysisField' ||
        namespace == 'Itil::NestedField'
    end

    def sandbox_remap_map_for(kind)
      case kind
      when :group then group_id_source_to_target
      when :department then department_id_source_to_target
      when :user then user_id_source_to_target
      when :risk_profile then risk_profile_id_source_to_target
      when :change_field then change_field_id_source_to_target
      when :change_status_value then change_status_value_id_source_to_target
      else {}
      end
    end

    def remapped_risk_profile_foreign_key(value)
      return value if value.nil? || (value.respond_to?(:blank?) && value.blank?)
      (risk_profile_id_source_to_target || {}).fetch(value.to_i, value)
    end

    def remap_condition_leaf_for_sandbox!(leaf)
      remap_change_field_suffix_in_condition_name!(leaf)
      remap_single_condition_lookup_values!(leaf)
    end

    def remap_change_field_suffix_in_condition_name!(condition)
      return unless condition.is_a?(Hash)

      map = change_field_id_source_to_target
      return if map.blank? || !map.is_a?(Hash) || map.empty?

      raw = condition_name_from_hash(condition)
      return if raw.blank?

      apply_change_field_suffix_remap!(condition, raw.to_s, map)
    end

    def condition_name_from_hash(condition)
      return condition[:name] if condition.key?(:name)
      return condition['name'] if condition.key?('name')

      nil
    end

    def apply_change_field_suffix_remap!(condition, name_str, map)
      m = name_str.match(/\A(.+)_(\d+)\z/)
      return unless m

      src = Integer(m[2], 10, exception: false)
      return if src.nil?

      tgt = map[src]
      return if tgt.blank?

      condition.delete('name')
      condition[:name] = "#{m[1]}_#{tgt}"
    end

    def remap_single_condition_lookup_values!(condition)
      return condition unless condition.is_a?(Hash)

      kind = lookup_remap_kind_for_condition(condition)
      return condition if kind.blank?

      map = sandbox_remap_map_for(kind)
      return condition if map.blank? || map.empty?

      apply_value_remap_to_condition!(condition, map)
    end

    def lookup_remap_kind_for_condition(condition)
      name = (condition[:name] || condition['name']).to_s
      CONDITION_FIELD_SANDBOX_REMAP[name].presence
    end

    def apply_value_remap_to_condition!(condition, map)
      raw = condition_value_from_hash(condition)
      return condition if raw.nil?

      condition.delete('value')
      condition[:value] = remap_condition_value_with_map(raw, map)
      condition
    end

    def condition_value_from_hash(condition)
      return condition[:value] if condition.key?(:value)
      return condition['value'] if condition.key?('value')

      nil
    end

    def remap_condition_value_with_map(value, map)
      case value
      when Array then value.map { |v| remap_scalar_with_map(v, map) }
      else remap_scalar_with_map(value, map)
      end
    end

    def remap_scalar_with_map(value, map)
      str = value.to_s
      return value unless str.match?(/\A\d+\z/)

      id = str.to_i
      tgt = map[id]
      return value if tgt.nil?

      value.is_a?(Integer) ? tgt : tgt.to_s
    end

    def transform_change_risk_profile_score_conditions_sandbox_ids!(model_hash)
      sc = model_hash[:score_conditions]
      return model_hash if sc.blank?

      sc = sc.deep_dup.deep_symbolize_keys
      fc = sc[:field_conditions]
      return model_hash unless fc.is_a?(Hash)

      fc.each_value { |entry| remap_all_condition_groups_in_entry!(entry) }

      model_hash[:score_conditions] = sc
      model_hash
    end

    def remap_all_condition_groups_in_entry!(entry)
      groups = entry[:condition_groups] || entry['condition_groups']
      return unless groups.is_a?(Array)

      groups.each { |group| remap_all_conditions_in_group!(group) }
    end

    def remap_all_conditions_in_group!(group)
      conds = group[:conditions] || group['conditions']
      return unless conds.is_a?(Array)

      conds.each { |c| remap_condition_leaf_for_sandbox!(c) if c.is_a?(Hash) }
    end

    def resolve_change_risk_condition_tree!(node)
      ChangeRiskConditionDataTree.walk!(node) { |leaf| resolve_change_risk_leaf_condition!(leaf) }
    end
  end

  class ChangeRiskSandboxValueResolver < ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver
    private

    def resolve_data_type(field_value)
      if field_value.is_a?(Array)
        field_value.map! { |val| val.is_a?(Integer) ? val.to_s : val }
      else
        field_value = field_value.is_a?(Integer) ? field_value.to_s : field_value
      end
      field_value
    end

    def resolve_field_value(field_name, field_value, type)
      return super if field_value.is_a?(String) && field_value.include?('$$')

      field = context.fields_based_on_type.detect { |f| f.name == field_name.to_s }
      return super unless field && context.should_transform_field?(field)

      str_val = field_value.to_s
      sid = Integer(str_val, 10, exception: false)
      plain_numeric =
        field_value.is_a?(Integer) ||
        (field_value.is_a?(String) && !sid.nil? && sid.to_s == str_val)
      return super unless plain_numeric

      resolve_sandbox_picklist_field_value(field, field_value, sid)
    end

    def resolve_sandbox_picklist_field_value(field, field_value, sid)
      picklists = context.field_picklists(field)
      pl_map = picklist_value_id_map_from_context
      cf_map = change_field_id_map_from_context
      sandbox_change_field_remap = cf_map.is_a?(Hash) && cf_map.any?

      if pl_map.is_a?(Hash) && pl_map.any?
        rid = pl_map[sid] || pl_map[sid.to_s]
        return context.resolve_picklist_value_by_id(picklists, rid) if rid.present?
      end

      return field_value if sandbox_change_field_remap

      context.resolve_picklist_value_by_id(picklists, field_value)
    end

    def picklist_value_id_map_from_context
      return context.picklist_value_id_source_to_target if context.respond_to?(:picklist_value_id_source_to_target, true)

      nil
    end

    def change_field_id_map_from_context
      return context.change_field_id_source_to_target if context.respond_to?(:change_field_id_source_to_target, true)

      nil
    end
  end

  class ChangeRiskSandboxConditionsImport <
        ItilBusinessRule::Services::InstanceManagement::ConfigImport::ChangeRiskSandboxConditionsResolver
    private

    def conditions_resolver
      ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver.new(
        context,
        value_resolver_cls: ChangeRiskSandboxValueResolver
      )
    end
  end
end
# rubocop:enable Cop/CopDisableFinder, Zeitwerk/Naming
