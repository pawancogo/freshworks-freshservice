# frozen_string_literal: true

module SandboxManagement
  module ChangeRiskConditionExport
    extend ActiveSupport::Concern

    included do
      attr_accessor :nested_choice_type
    end

    def field_type(type = :change)
      if type.to_s == 'Itil::ChangeAnalysisField'
        :change_analysis
      else
        :change
      end
    end

    alias module_name field_type

    def field_configuration_type(field_type = nil)
      ft = (field_type || evaluate_on || :change).to_sym
      if %i[current_user requester requested_for].include?(ft)
        :UserFieldConfiguration
      elsif ft == :change_analysis
        :ChangeAnalysisFieldConfiguration
      else
        :ChangeFieldConfiguration
      end
    end

    def picklists_configuration_type(nested_choice_type)
      nested_choice_type.eql?(:category) ? :ItilSharedPicklistConfiguration : :ChangePicklistConfiguration
    end

    def change_risk_evaluate_on_to_sym(field_type = nil)
      raw = field_type.presence || (respond_to?(:evaluate_on) && evaluate_on).presence || :change
      case raw.to_s
      when 'Itil::ChangeAnalysisField', 'change_analysis'
        :change_analysis
      else
        sym = raw.to_sym
        if %i[current_user requester requested_for].include?(sym)
          sym
        else
          :change
        end
      end
    end

    def fields_based_on_type(field_type = nil)
      ft = change_risk_evaluate_on_to_sym(field_type)
      if %i[current_user requester requested_for].include?(ft)
        Account.current.contact_form.contact_fields_from_cache
      else
        change_risk_sandbox_workspace&.change_fields_with_planning || []
      end
    end

    def field_picklists(field)
      field.picklist_values
    end

    def should_transform_field?(field)
      field && (field.field_type.eql?('custom_multi_select_dropdown') || field.field_type.eql?('custom_dropdown'))
    end

    def resolve_picklist_value_by_id(picklists, field_value)
      return field_value if field_value.blank?

      choice_id = parse_choice_id_from_value(field_value)
      if picklists.respond_to?(:find_by)
        picklists.find_by(id: choice_id)&.display_id || field_value
      else
        Array(picklists).detect { |choice| choice.id.to_s == choice_id.to_s }&.display_id || field_value
      end
    end

    def transform_field_name?(_field_name)
      true
    end

    def choice_column(_field, _type)
      :display_id
    end

    def transform_field_name(field_name, _evaluate_on)
      field_name
    end

    def field_api_name(field_name, field_type)
      fields = fields_based_on_type(field_type)
      needle = field_name.to_s
      field = fields.detect { |f| f.name.eql?(needle) } \
        || fields.detect { |f| f.try(:column_name).to_s.eql?(needle) }
      return field_name if field.blank? || field.try(:default_field?)

      add_sandbox_marker(field, field_configuration_type(field_type))
    end

    def export_change_risk_condition_leaf_for_config_export!(condition)
      self.evaluate_on = condition[:evaluate_on] if respond_to?(:evaluate_on=)
      config_export_conditions_transformer.call(condition)
      append_change_risk_bo_api_name_for_sandbox_export!(condition)
    end

    def fields_list
      case evaluate_on.to_s
      when 'requester', 'requested_for', 'current_user'
        Account.current.contact_form.contact_fields_from_cache
      else
        change_risk_sandbox_workspace&.change_fields_with_planning || []
      end
    end

    def field_column_name(field)
      field.column_name
    end

    def field_module_type(field_type = nil)
      ft = (field_type || try(:evaluate_on) || :change).to_sym
      if %i[current_user requester requested_for].include?(ft)
        :UserFieldConfiguration
      elsif ft == :change_analysis
        :ChangeAnalysisFieldConfiguration
      else
        :ChangeFieldConfiguration
      end
    end

    def field_choice_module_type
      :ChangePicklistConfiguration
    end

    def nested_choice_module_type
      (nested_choice_type.present? && nested_choice_type.eql?('category')) ? 'ItilSharedPicklistConfiguration' : 'ChangePicklistConfiguration'
    end

    def resolve_source_value(field_value)
      field_value
    end

    # Remaps change status condition values (Itil change status value row ids) using
    # sandbox_data api_markers only (ChangeFieldStatusConfiguration → change_status_value_id_source_to_target).
    def resolve_status_value(field_value)
      return field_value if field_value.blank?

      map = change_status_value_id_source_to_target if respond_to?(:change_status_value_id_source_to_target, true)
      return field_value if map.blank? || !map.is_a?(Hash) || map.empty?

      remap_change_status_scalar_with_map(field_value, map)
    end

    def resolve_field_name(field_name, _evaluate_on)
      field_name
    end

    def resolve_lookup_value(_field_name, field_value)
      field_value
    end

    def resolve_custom_object_data_source_in_condition(condition)
      return condition unless condition.is_a?(Hash)

      purge_bo_marker_keys_from_condition!(condition)
      return condition unless custom_object_lookup_condition?(condition)

      remap_bo_data_source_in_condition!(condition)
      condition
    end

    private

    def remap_change_status_scalar_with_map(value, map)
      str = value.to_s
      return value unless str.match?(/\A\d+\z/)

      id = str.to_i
      tgt = map[id]
      return value if tgt.nil?

      value.is_a?(Integer) ? tgt : tgt.to_s
    end

    def detect_change_status_row(statuses, raw)
      statuses.detect { |s| s.status_id.to_s == raw } ||
        statuses.detect { |s| s.id.to_s == raw } ||
        statuses.detect { |s| s.respond_to?(:value) && s.value.to_s == raw }
    end

    def parse_choice_id_from_value(value)
      return value if value.blank?

      value.to_s.include?('$$') ? value.to_s.split('$$').last : value
    end

    def append_change_risk_bo_api_name_for_sandbox_export!(condition)
      ds = condition[:data_source].to_s
      # Leaves are deep_symbolize_keys'd before export; compare as strings like import-side guards.
      ft = (condition[:field_type] || condition['field_type']).to_s
      eo = (condition[:evaluate_on] || condition['evaluate_on']).to_s
      is_lookup = %w[custom_lookup custom_multi_lookup custom_lookup_bigint].include?(ft) &&
        %w[ticket change service_request current_entity].include?(eo)
      return unless is_lookup && ds.starts_with?('bo_')

      bo_id = ds[3..-1].to_i
      bo = Account.current.business_objects.find_by(id: bo_id)
      if bo.present?
        marker = add_sandbox_marker(bo, :BusinessObjectConfiguration)
        if marker.present?
          condition[:bo_sandbox_marker] = marker
        else
          Rails.logger.info('message = Change Risk sandbox: custom object marker blank '\
            "| marker = #{marker.inspect} | condition = #{condition.inspect}")
        end
      else
        Rails.logger.info("message = Change Risk sandbox: invalid custom object data_source | condition = #{condition.inspect}")
      end
    end

    def change_risk_sandbox_workspace
      return Workspace.current if Workspace.current.present?

      workspace_from_policy ||
        workspace_from_risk_profile ||
        workspace_from_self ||
        workspace_from_business_rule
    end

    def purge_bo_marker_keys_from_condition!(condition)
      condition.delete(:bo_sandbox_marker) || condition.delete(:bo_api_name)
      condition.delete('bo_sandbox_marker')
      condition.delete('bo_api_name')
    end

    def custom_object_lookup_condition?(condition)
      ft = (condition[:field_type] || condition['field_type']).to_s
      eo = (condition[:evaluate_on] || condition['evaluate_on']).to_s
      %w[custom_lookup custom_lookup_bigint custom_multi_lookup].include?(ft) &&
        %w[ticket change service_request current_entity].include?(eo)
    end

    def remap_bo_data_source_in_condition!(condition)
      ds = condition[:data_source].presence || condition['data_source']
      raw_id = bo_numeric_id_from_data_source(ds)
      return if raw_id.blank?

      h = business_object_id_map_for_remap
      mapped = h.is_a?(Hash) ? h[raw_id] : nil
      final_id = mapped.presence || raw_id
      condition[:data_source] = "bo_#{final_id}"
    end

    def bo_numeric_id_from_data_source(data_source)
      return data_source if data_source.is_a?(Integer)

      m = data_source.to_s.match(/\Abo_(\d+)\z/)
      m && m[1].to_i
    end

    def business_object_id_map_for_remap
      return business_object_id_source_to_target if respond_to?(:business_object_id_source_to_target)

      nil
    end

    def workspace_from_policy
      policy.workspace if respond_to?(:policy) && policy&.workspace
    end

    def workspace_from_risk_profile
      risk_profile.workspace if respond_to?(:risk_profile) && risk_profile&.workspace
    end

    def workspace_from_self
      workspace if respond_to?(:workspace) && workspace
    end

    def workspace_from_business_rule
      business_rule.workspace if respond_to?(:business_rule) && business_rule&.workspace
    end
  end
end
