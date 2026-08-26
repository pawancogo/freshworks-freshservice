# frozen_string_literal: true

module Itil::ConstructLookupField
  include LookupFields::Constants

  # Constructs a lookup field with various configuration options
  #
  # @param field_obj [Object] The field object containing lookup configuration
  # @param obj_name [String] The object name for the field
  # @param field_name [String] The field name
  # @param element_class [String] CSS class for the element
  # @param field_value [Object] The current field value
  # @param multiple [Boolean] Whether the field supports multiple selections (default: false)
  # @param is_scoped_to_workspace [Boolean] Indicates if the lookup should be workspace specific.
  #   When true, the lookup is scoped to the current workspace and is module-specific.
  #   This parameter is passed only from applicable modules that require workspace-specific lookups. (default: false)
  def construct_lookup_field(field_obj, obj_name, field_name, element_class, field_value, multiple = false, workspace_id = nil, is_scoped_to_workspace = false)
    mod = module_name(field_obj)
    placeholder = mod.eql?('change') ? field_obj.placeholder : ' '
    multi_class = multiple ? 'multiple ' : ''
    multi_lookup_class = '-multiple' if multiple
    entity_ws_id = workspace_id || (@ticket || @item).try(:workspace_id)
    return build_location_select_field(obj_name, field_name, element_class, multi_class, placeholder, field_value, multiple, mod) if location_lookup?(field_obj)
    build_text_field(obj_name, field_obj, element_class, multi_lookup_class, multi_class, placeholder, field_value, mod, entity_ws_id, is_scoped_to_workspace)
  end

  private

  def location_lookup?(field_obj)
    DATA_SOURCES_TOKEN_BY_KEY.key(:locations) == field_obj.data_source && WorkspaceStrategies::Helpers::LookupField.fetch('location_hierarchy_search?')
  end

  def build_location_select_field(obj_name, field_name, element_class, multi_class, placeholder, field_value, multiple, mod)
    options = {}
    selected_value = multiple ? field_value.map { |x| x[:id] } : [field_value.dig(:id)] if field_value.present?
    options[:include_blank] = '...' unless multiple
    select(obj_name, field_name, [], options,
           { multiple: multiple, class: "select2 location_lookup select2-offscreen #{element_class} #{multi_class}", rel: 'inputselectbox', placeholder: placeholder, 'data-domhelper-name': field_name, 'data-field-name': field_name, 'data-module-name': mod, lookup_value: selected_value.to_json })
  end

  def build_text_field(obj_name, field_obj, element_class, multi_lookup_class, multi_class, placeholder, field_value, mod, entity_ws_id, is_scoped_to_workspace)
    field_value = field_value if field_value
    field_condition = field_obj.lookup_condition_fields.join(',') if field_obj.bo_lookup?
    text_field(obj_name, field_obj.name,
               class: "#{element_class} #{field_obj.dom_type} lookup-autocomplete#{multi_lookup_class} #{multi_class} autocomplete_dropdown", placeholder: placeholder,
               'data-domhelper-name': field_obj.name, 'data-field-name': field_obj.name,  rel: 'inputselectbox', lookup_value: field_value.to_json, 'data-module-name': mod, 'data-field-source': field_obj.data_source_label, 'data-condition': field_condition , 'data-ws-id': entity_ws_id, 'data-is-scoped-to-workspace': is_scoped_to_workspace, input_short_message: I18n.t('js_translations.select2.input_too_short', minCharacter: 2))
  end

  def module_name(field)
    if field.is_a?(Itil::ChangeField)
      'change'
    elsif field.is_a?(Helpdesk::TicketField)
      'ticket'
    end

  end
end
