# frozen_string_literal: true
module Asset
  class FieldsWrapper
    include Rails.application.routes.url_helpers
    include Asset::CiTypeToAssetType
    include DateTimeFormatter
    include Va::WfAutomationDefinition
    include Cmdb::CmdbHelper

    FILTER_FIELDS = %w(ci_type_id impact end_of_life is_discovery_enabled usage_type author_type author_id created_at last_updated_source last_updated_source_id updated_at location_id department_id agent_id user_id group_id workspace_id sources)
    DATA_TABLE_FIELDS = %w(name ci_type_id asset_tag impact end_of_life is_discovery_enabled author_type author_id created_at last_updated_source last_updated_source_id updated_at location_id department_id agent_id user_id group_id workspace_id sources)
    RENAME_FIELD = { 'author_id' => 'created_user_id', 'last_updated_source_id' => 'last_updated_user_id'} # Renaming the field names from asset_root_fields.yml
    RETAIN_FIELD_NAME = %w(impact) # retain the value of 'field_name' key in asset_root_fields.yml while constructing a field

    def asset_overview_fields
      asset_fields = erm_fields_filter(general_overview_fields)
      # To-Do: Add type specific fields and categories
      asset_fields.each do |field_hash|
        field_hash['overview_label'] = translate(field_hash)
      end
      asset_fields
    end

    def hyperlink_name_label_mapping
      mapping = {}
      root_fields.select! { |field| field['field_options']['association'].present? }.map { |f| mapping[f['field_name']] = f['field_label'] }
      mapping.reject! { |key, _value| %w(workspace_id ci_type_id).include?(key)  }
      mapping
    end

    def hyperlink_activity_names
      hyperlink_name_label_mapping.keys
    end

    def hyperlink_activity_keys # this method is introduced and made use to support backward compatibility in asset activity migration
      hyperlink_activity_names.map { |field| field.gsub('_id', '_name') }
    end

    def activity_date_only_field_names
      root_fields.filter_map { |field| date_only_field?(field) ? field['field_name'] : nil }
    end

    def activity_date_time_field_names
      fields = root_fields.filter_map { |field| date_time_field?(field) ? field['field_name'] : nil }
      fields.reject! { |field| %w(created_at updated_at).include?(field) }
    end

    def admin_root_fields
      # returns root fields separated by category for admin#ci_types_edit page
    end

    def workflow_fields(scenario)
      send("workflow_#{scenario}_fields")
    end

    def api_fields
      erm_fields_filter(root_fields)
    end

    def export_root_field_headers
      # returns root fields for export
      filtered_fields = erm_fields_filter(root_fields)
      configure_export_properties(filtered_fields)
    end

    def asset_filter_fields
      filter_fields = erm_fields_filter(root_fields.select { |field| FILTER_FIELDS.include?(field['field_name']) } )
      filter_fields_data = {}
      filter_fields.each do |field|
        filter_fields_data[field['field_name'].to_sym] = construct_filter_field(Asset::Services::ListPageFieldData.new({ field: field, fetch_choices: true, source: 'filter' }).call)
      end
      filter_fields_data
    end

    %w(data_table association).each do |meth_name|
      define_method("asset_#{meth_name}_fields") do
        fields = erm_fields_filter(root_fields.select { |field| DATA_TABLE_FIELDS.include?(field['field_name']) }, (meth_name == 'association') ? ['sources'] : nil )
        fields_data = []
        fields.each do |field|
          fields_data << send("construct_#{meth_name}_field", Asset::Services::ListPageFieldData.new({ field: field, fetch_choices: false, source: meth_name }).call)
        end
        fields_data
      end
    end

    private

    def root_fields
      Cmdb::CmdbConstants::ASSET_DEFAULT_ROOT_FIELDS.deep_dup
    end

    def custom_root_fields
      # TO be used while introducing custom root fields
    end

    def type_fields(asset_type)
      # To-Do: returns all fields supported in the asset type in the hierarchical order
    end

    def general_overview_fields
      # + custom_root_fields
      root_fields.select! { |field| field['category'].eql?('general') }
    end

    def date_only_field?(field)
      field['col_type'].eql?('date_only')
    end

    def date_time_field?(field)
      field['col_type'].eql?('date')
    end

    def construct_association_field(field)
      field[:name] = field_name(field)
      label = %w(created_at updated_at group_id).include?(field['field_name']) ? "cmdb.items.filters.default_columns.#{field['field_name']}" : traslation_key("ci_type_fields.#{field['field_type']}", "ci_type_fields.default_#{field['field_name']}")
      label = ci_type_to_asset_type(label.dup) if field['field_name'] == 'ci_type_id'
      label = 'cmdb.items.new.department_msp' if field['field_name'] == 'department_id' && Account.current.msp_enabled?
      field[:label] = label
      field
    end

    def construct_filter_field(field)
      field_hash = {}
      field_hash[:condition] = field['field_name'].to_sym
      field_hash[:name] = %w(created_at updated_at group_id).include?(field['field_name']) ? I18n.t("cmdb.items.filters.default_columns.#{field['field_name']}") : translate(field)
      field_hash[:container] = field['field_options']['domtype'].to_sym
      field_hash[:operator] = field['field_options']['operator'].to_sym
      field_hash[field_hash[:operator].to_sym] = field_hash[:container] if field_hash[:operator]
      field_hash[:options] = field['choices'].nil? ? [] : field['choices']
      field_hash[:value] = ''
      field_hash[:f_type] = :default
      field_hash[:ff_name] = 'default'
      field_hash
    end

    def construct_data_table_field(field)
      field[:name] = field_name(field)
      field[:name] = 'workspace' if field['field_name'] == 'workspace_id'
      field[:label] = %w(created_at updated_at group_id).include?(field['field_name']) ? "cmdb.items.filters.default_columns.#{field['field_name']}" : traslation_key("ci_type_fields.#{field['field_type']}", "ci_type_fields.default_#{field['field_name']}")
      field[:position] = field['field_options']&.[]('position')
      field[:selected] = field['field_options']&.[]('selected')
      association_info(field)
      field[:column] = field_name(field)
      field[:constant_method] = field['field_options']['method_name'].to_sym if field['field_name'] == 'impact'
      field
    end

    def association_info(field)
      field[:association] = field['field_options']['association'].to_sym if field['field_options']&.[]('association')
      field[:join] = field['field_options']['join'] if field['field_options']&.[]('join')
      field[:association_key] = field['field_options']['association_key'].to_sym if field['field_name'] == 'workspace_id'
    end

    def workflow_filter_fields
      filter_fields = erm_fields_filter(root_fields.select! { |field| WF_FILTER_FIELDS.include?(field['field_name']) })
      filter_fields_data = []
      filter_fields.each do |field|
        next if field['field_name'] == 'group_id' && !populate_node_choice(field)
        filter_fields_data << construct_wf_filter_field(Asset::Services::WorkflowFieldData.new({ field: field, source: 'filter' }).call)
      end
      filter_fields_data
    end

    def construct_wf_filter_field(field)
      field_hash = {}
      if field['field_name'] == 'workspace_id'
        field_hash = workflow_workspace_data[:condition]
      else
        field_hash[:name] = (RENAME_FIELD[field['field_name']].present? ? RENAME_FIELD[field['field_name']].to_sym : field['field_name'].to_sym)
        field_hash[:value] = translate(field)
        field_hash[:domtype] = field['field_options']['domtype']&.to_sym
        field_hash[:choices] = field['additional_choices'].nil? ? field['choices'] : field['additional_choices'].concat(field['choices'])
        field_hash[:operatortype] = field['field_options']['operatortype']&.to_sym
        field_hash[:data_url] = field['field_options']['choices_data_url'] if field['field_options']['choices_data_url'].present?
        field_hash.merge!(dep_hash) if field['field_name'] == 'department_id'
      end
      field_hash
    end

    def workflow_action_fields
      action_fields = erm_fields_filter(root_fields.select! { |field| WF_ACTION_FIELDS.include?(field['field_name']) })
      action_fields_data = []
      action_fields.each do |field|
        next if field['field_name'] == 'workspace_id' && !populate_workflow_workspace_data?
        action_fields_data << construct_wf_action_field(Asset::Services::WorkflowFieldData.new({ field: field, source: 'action' }).call)
      end
      action_fields_data
    end

    def construct_wf_action_field(field)
      field_hash = {}
      if field['field_name'] == 'workspace_id'
        field_hash = workflow_workspace_data[:action]
      else
        field_hash[:name] = field['field_name'].to_sym
        field_hash[:value] = (field['field_name'] == 'department_id') ? msp_content_change('dispatch.set_department') : I18n.t(traslation_key("admin.observer_rule.set_#{field['field_label'].gsub('-', '').parameterize('_')}_as", "admin.observer_rule.set_#{field['field_name']}_as"))
        field_hash[:domtype] = field['field_options']['domtype']&.to_sym
        field_hash[:choices] = field['additional_choices'].nil? ? field['choices'] : field['additional_choices'].concat(field['choices'])
        field_hash[:field_type] = field['field_options']['field_type'].to_sym if field['field_options']['field_type'].present?
        field_hash[:data_url] = field['field_options']['choices_data_url'] if field['field_options']['choices_data_url'].present?
        field_hash[:unique_action] = field['field_options']['unique_action']
        field_hash.merge!(action_dep_hash) if field['field_name'] == 'department_id'
      end
      field_hash
    end

    def workflow_event_fields
      event_fields = erm_fields_filter(root_fields.select! { |field| WF_EVENT_FIELDS.include?(field['field_name']) })
      event_fields_data = {}
      event_fields.each do |field|
        next if field['field_name'] == 'group_id' && !populate_node_choice(field)
        event_fields_data[field['field_name'].to_sym] = construct_wf_event_field(Asset::Services::WorkflowFieldData.new({ field: field, source: 'event' }).call)
      end
      event_fields_data
    end

    def construct_wf_event_field(field)
      field_array = []
      if field['field_name'] == 'workspace_id'
        field_array = workflow_workspace_data[:event] || non_global_wf_data[:event]
        field_array[3] = [['--'.freeze, I18n.t('any_val.any') ]].concat(workspace_choices) if field_array[3].present?
      else
        field_array << field['field_name']&.to_sym
        field_array << "#{field['field_label'].gsub('-', '').parameterize('_')}_is_changed".to_sym
        field_array << field['field_options']['domtype']&.to_sym
        field_array << (field['additional_choices'].nil? ? field['choices'] : field['additional_choices'].concat(field['choices']))
        field_array << field['field_options']['event_type']
      end
      field_array
    end

    def workflow_placeholder_fields
      placeholders = erm_fields_filter(root_fields.select! { |field| WF_PLACEHOLDER_FIELDS.include?(field['field_name']) })
      placeholders_data = []
      placeholders_data << ['{{asset.display_id}}', I18n.t('cmdb.items.new.display_id'), '', 'asset_display_id']
      placeholders.each do |field|
        placeholders_data << construct_wf_placeholder_field(Asset::Services::WorkflowFieldData.new({ field: field, source: 'placeholder'}).call)
      end
      placeholders_data
    end

    def construct_wf_placeholder_field(field)
      field_data = []
      placeholders = field&.[]('placeholder')
      field_data << "{{asset.#{placeholders[0]['name']}}}"
      field_data << translate(field)
      if Account.current.er_timezone_message? && date_time_field?(field)
        field_data << I18n.t('js_translations.filter_component.placeholders.date_field_info')
      else
        field_data << ''
      end
      field_data << placeholders[0]['value']
      field_data << {nested: construct_wf_nested_placeholder_field(placeholders.drop(1), field['field_name'])} if placeholders.length > 1
      field_data
    end

    def construct_wf_nested_placeholder_field(nested_placeholder, field_name)
      nested_field_data = []
      nested_placeholder.each do |field|
        field_data = []
        field_data << "{{asset.#{field['name']}}}"
        field_data << I18n.t(traslation_key("cmdb.items.filters.default_columns.#{field['name']}", "cmdb.items.filters.default_columns.#{field['value']}"))
        field_data << ''
        field_data << field['value']
        nested_field_data << field_data
      end
      nested_field_data
    end

    def erm_fields_filter(fields, filter = nil)
      fields.delete_if { |field| field['field_name'] == 'workspace_id' } unless Account.current.multi_workspace_mode?
      fields.delete_if { |field| filter.include?(field['field_name']) } if filter.present?
      fields
    end

    def configure_export_properties(asset_default_fields)
      asset_default_fields.each do |field_config|
        field_config[:label] = translate(field_config)
        field_config[:value] = field_config.dig('field_options', 'method_name') || field_config['field_name']
        field_config[:selected] = field_config.dig('field_options', 'default_export_selected') || false
      end
      asset_default_fields
    end

    def field_name(field)
      return field['field_name'] if RETAIN_FIELD_NAME.include?(field['field_name'])
      field.dig('field_options', 'method_name') || field['field_name']
    end

    def translate(field)
      if field['field_name'] == 'ci_type_id'
        I18n.t(ci_type_to_asset_type('cmdb.items.new.ci'.dup))
      elsif field['field_name'] == 'department_id'
        msp_content_change('cmdb.items.new.department')
      else
        I18n.t(traslation_key("ci_type_fields.default_#{field['field_name']}", "ci_type_fields.#{field['field_type']}"))
      end
    end

    def traslation_key(key1, key2)
      I18n.exists?(key1) ? key1 : key2
    end

    def msp_content_change(content)
      Account.current.msp_enabled? ? I18n.t("#{content}_msp") : I18n.t(content)
    end

    def department_search_enabled?
      Account.current.department_search_enabled?
    end

    def populate_workflow_workspace_data?
      Workspace.multi_workspace_mode? && check_global_workspace?
    end

    def module_type # used in workflow_workspace_data method in lib/va/wf_automation_definition.rb
      :asset
    end
  end
end
