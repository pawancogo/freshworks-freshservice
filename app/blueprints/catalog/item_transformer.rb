# frozen_string_literal: true
module Catalog
  class ItemTransformer < InstanceManagementTransformer
    IM = InstanceManagement::InternalInstanceConfig::Constants

    OPERATORS_WITHOUT_IM_REF_VALUE = %w[is_empty is_not_empty].freeze
    CONDITION_GROUP_KEYS = %w[all any].freeze

    LOOKUP_FIELD_TO_IM_MODULE = {
      'department' => 'DepartmentConfiguration',
      'location_id' => 'LocationConfiguration',
      'reporting_manager' => 'UserConfiguration'
    }.freeze

    class << self
      def im_lookup_key_and_module_for_requester_rule(lookup_key)
        key = lookup_key.to_s.strip
        return [nil, nil] unless LOOKUP_FIELD_TO_IM_MODULE.key?(key)

        [key, LOOKUP_FIELD_TO_IM_MODULE[key]]
      end
    end

    def transform(result_hash, object, options = {})
      transform_config(result_hash, object)
      transform_agent_groups(result_hash, object)
      transform_agent_ws_visibilities(result_hash, object)
      transform_requester_groups(result_hash, object)
      transform_additional_items(result_hash, object)
      transform_attached_product(result_hash, object)
      transform_asset_type(result_hash, object)
      transform_checklist_template_mappings_export(result_hash, object)
      transform_checklist_template_dependencies_from_mappings(object)
    end

    def apply_config_dependency_transforms!(catalog_item)
      transform_config({}, catalog_item)
      transform_checklist_template_dependencies_from_mappings(catalog_item)
    end

    def transform_config(result_hash, object)
      c = object.configs
      c || return
      ::InstanceManagement::Utils.each_requested_for_condition(c) do |cond, mod, klass|
        o = mod.find_by(id: cond['value'])
        o && (cond['value'] = construct_dependency(o, cond['value'], klass))
        o || (cond['value'] = ::InstanceManagement::Utils.apply_not_transformed_mark(cond['value']))
      end
      result_hash[:configs] = c
    end

    def transform_checklist_template_mappings_export(result_hash, catalog_item)
      return unless Account.current.esm_agent_checklist?

      payload = fetch_checklist_mappings(catalog_item, include: IM::CHECKLIST_TEMPLATE_MAPPINGS_INCLUDE_TEMPLATE)
      return if payload.nil?

      rows = normalize_mappings_list(payload).filter_map { |raw| embedded_checklist_mapping_export_row(raw) }
      result_hash[:checklist_template_mappings] = rows
    end

    def transform_checklist_template_dependencies_from_mappings(catalog_item)
      return unless Account.current.esm_agent_checklist?

      payload = fetch_checklist_mappings(catalog_item, include: IM::CHECKLIST_TEMPLATE_MAPPINGS_INCLUDE_TEMPLATE)
      return if payload.nil?

      construct_checklist_template_remote_dependencies_from_payload(payload, catalog_item)
      construct_mapping_rule_field_dependencies_from_payload(payload)
    end

    private

    def checklist_template_module_active?
      InstanceServiceModuleMapping.active_remote_modules.exists?(
        module_config_name: IM::CHECKLIST_TEMPLATE_MODULE_CONFIG
      )
    end

    def normalize_mappings_list(payload)
      return [] if payload.blank?

      list = payload.deep_stringify_keys['checklist_template_mappings']
      list.is_a?(Array) ? list : []
    end

    def construct_checklist_template_remote_dependencies_from_payload(payload, catalog_item)
      dependency_hash[:dependencies] ||= []
      return unless checklist_template_module_active?
      return if catalog_item.nil? || catalog_item.id.blank? || catalog_item.display_id.blank?

      seen_template_keys = {}
      normalize_mappings_list(payload).each do |raw|
        template_id = extract_checklist_template_id(raw)
        next if template_id.blank?

        dedupe_key = template_id.to_s
        next if seen_template_keys[dedupe_key]

        seen_template_keys[dedupe_key] = true
        construct_remote_dependency(
          template_id,
          IM::CHECKLIST_TEMPLATE_MODULE_CONFIG,
          IM::CHECKLIST_TEMPLATE_ENTITY_TYPE,
          workspace_id: catalog_item.workspace_id
        )
      end
    end

    def extract_checklist_template_id(raw)
      return nil unless raw.is_a?(Hash)

      template = raw['checklist_template']
      template.is_a?(Hash) ? template['id'].presence : nil
    end

    # Registers department / location / requester-user / cf_* fields referenced in condition rules as
    # dependencies so sandbox import can resolve im_ref lookups and render cf_* fields.
    def construct_mapping_rule_field_dependencies_from_payload(payload)
      dependency_hash[:dependencies] ||= []

      normalize_mappings_list(payload).each do |raw|
        next unless raw.is_a?(Hash)
        conditions = raw['conditions']
        next unless conditions.is_a?(Hash)

        walk_condition_rules(conditions) { |rule| register_mapping_rule_field_dependency(rule) }
      end
    end

    def register_mapping_rule_field_dependency(rule)
      return unless rule.is_a?(Hash)
      return unless %w[requester requested_for].include?(rule['evaluate_on'].to_s)
      return if OPERATORS_WITHOUT_IM_REF_VALUE.include?(rule['operator'].to_s)

      raw_name = rule['name'].to_s.strip
      return if raw_name.blank?

      return register_custom_user_field_dependency(raw_name) if raw_name.start_with?('cf_')

      register_lookup_field_dependency(raw_name, rule['value'])
    end

    def register_custom_user_field_dependency(raw_name)
      field = custom_user_field_by_name(raw_name)
      return if field.blank?

      construct_dependency(field, raw_name, :UserFieldConfiguration)
    end

    def register_lookup_field_dependency(raw_name, raw_value)
      lookup_key, mod = self.class.im_lookup_key_and_module_for_requester_rule(raw_name)
      return if mod.blank?

      Array(raw_value).each do |val|
        next if val.is_a?(Hash)
        next unless integer_like_id?(val)

        id = val.to_i
        record = lookup_record_for_field(lookup_key, id)
        next if record.blank?

        construct_dependency(record, id, mod.to_sym)
      end
    end

    def lookup_record_for_field(field_name, id)
      case field_name
      when 'department'
        Itil::Department.find_by(id: id)
      when 'location_id'
        Cmdb::Location.find_by(id: id)
      when 'reporting_manager'
        User.find_by(id: id)
      end
    end

    def transform_agent_groups(result_hash, object)
      group_ids = object.agent_group_visibilities.collect(&:group_id)
      return if group_ids.blank?
      group_api_names = Group.where(id: group_ids).collect(&:api_name)
      result_hash[:agent_group_visibilities] = { group_id:  group_api_names }
    end

    def transform_agent_ws_visibilities(result_hash, object)
      workspace_ids = object.agent_workspace_visibilities.collect(&:group_id)
      return if workspace_ids.blank?
      workspace_api_names = Workspace.where(display_id: workspace_ids).collect(&:api_name)
      result_hash[:agent_workspace_visibilities] = { group_id: workspace_api_names}
    end

    def transform_requester_groups(result_hash, object)
      requester_ids = object.requester_group_visibilities.collect(&:group_id)
      return if requester_ids.blank?
      requester_api_names = Itil::RequesterGroup.where(id: requester_ids).collect(&:api_name)
      result_hash[:requester_group_visibilities] = { group_id: requester_api_names }
    end

    def transform_additional_items(result_hash, object)
      item_mappings = object.item_mappings.includes(:item)
      return if item_mappings.blank?

      result_hash[:item_mappings_attributes] = item_mappings.map do |item_mapping|
        next if item_mapping.additional.blank? || item_mapping.additional.workspace.deleted?
        [item_mapping.mandatory, construct_dependency(item_mapping.additional, item_mapping.additional_item_id, :CatalogItemConfiguration), item_mapping.additional.workspace.api_name]
      end.compact
    end

    def transform_asset_type(result_hash, object)
      return if object.ci_type_id.blank?
      result_hash[:ci_type_id] = construct_dependency(object.ci_type, object.ci_type_id, :AssetTypeConfiguration)
    end

    def transform_attached_product(result_hash, object)
      return if object.product_id.blank? || object.software?
      product = object.product
      result_hash[:product_id] = construct_dependency(product, object.product_id, :ProductConfiguration)
    end

    def embedded_checklist_mapping_export_row(raw)
      return unless raw.is_a?(Hash)

      template = raw['checklist_template']
      template_api_name = template['api_name'] if template.is_a?(Hash)
      return if template_api_name.blank?

      row = {
        checklist_template_api_name: template_api_name,
        mapping_type: raw['mapping_type'],
        checklistable_type: 'catalog_item'
      }
      row[:position] = raw['position'] if raw['position'].present?
      row[:conditions] = export_conditions_for_embedded_dump(raw['conditions']) if raw['conditions'].present?
      row[:api_name] = raw['api_name'] if raw['api_name'].present?
      row
    end

    # Full condition tree with lookup ids replaced by im_ref hashes for target-side resolve().
    def export_conditions_for_embedded_dump(conditions)
      tree = JSON.parse(conditions.to_json)
      walk_condition_rules(tree) { |rule| rewrite_rule_for_export!(rule) }
      tree
    end

    def walk_condition_rules(conditions)
      return unless conditions.is_a?(Hash)

      arr = conditions['all']
      arr = conditions['any'] unless arr.is_a?(Array)
      return unless arr.is_a?(Array)

      arr.each do |node|
        next unless node.is_a?(Hash)
        next if CONDITION_GROUP_KEYS.any? { |key| (node[key] || node[key.to_sym]).is_a?(Array) }

        yield node
      end
    end

    def rewrite_rule_for_export!(rule)
      return unless rule.is_a?(Hash)

      rule.delete('initial_selected_option')
      return unless %w[requester requested_for].include?(rule['evaluate_on'].to_s)
      return if OPERATORS_WITHOUT_IM_REF_VALUE.include?(rule['operator'].to_s)

      raw_name = rule['name'].to_s.strip

      # cf_* slot names are account-specific; swap to the stable ContactField entity_api_name.
      rewrite_custom_user_field_rule_for_export!(rule, raw_name) if raw_name.start_with?('cf_')

      lookup_key, mod = self.class.im_lookup_key_and_module_for_requester_rule(raw_name)
      return if mod.blank?

      rule['value'] = export_lookup_value_as_im_refs(rule['value'], lookup_key, mod)
    end

    def rewrite_custom_user_field_rule_for_export!(rule, raw_name)
      field = custom_user_field_by_name(raw_name)
      api = field.safe_send(:entity_api_name) if field.present?

      if api.blank?
        rule['name'] = ::InstanceManagement::Utils.apply_not_transformed_mark(raw_name)
        return
      end

      rule['name'] = api
    end

    def custom_user_field_by_name(name)
      (@custom_user_field_by_name ||= Account.current.all_contact_fields.index_by(&:name))[name]
    end

    def export_lookup_value_as_im_refs(val, field_name, module_type)
      ws = Workspace.current&.api_name
      if val.is_a?(Array)
        val.map { |value| single_lookup_to_im_ref(value, field_name, module_type, ws) }
      else
        single_lookup_to_im_ref(val, field_name, module_type, ws)
      end
    end

    def single_lookup_to_im_ref(value, field_name, module_type, workspace_api_name)
      return value if value.is_a?(Hash)
      return value unless integer_like_id?(value)

      id = value.to_i
      api = api_name_for_lookup_field(field_name, id)
      return ::InstanceManagement::Utils.apply_not_transformed_mark(value) if api.blank?
      {
        'im_ref' => {
          'module_type' => module_type,
          'api_name' => api,
          'workspace_api_name' => workspace_api_name
        }.compact
      }
    end

    def api_name_for_lookup_field(field_name, id)
      case field_name
      when 'department'
        Itil::Department.find_by(id: id)&.api_name
      when 'location_id'
        Cmdb::Location.find_by(id: id)&.api_name
      when 'reporting_manager'
        User.find_by(id: id)&.api_name
      end
    end

    def integer_like_id?(value)
      value.is_a?(Integer) || (value.is_a?(String) && value.match?(/\A\d+\z/))
    end

    def fetch_checklist_mappings(catalog_item, include: nil)
      TaskManagement::Service.fetch_checklist_template_mappings(
        workspace_id: catalog_item.workspace_id,
        checklistable_type: 'catalog_item',
        checklistable_id: catalog_item.id,
        include: include
      )
    rescue TaskManagement::Service::ChecklistMappingsError, StandardError
      nil
    end
  end
end
