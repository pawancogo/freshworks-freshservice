# frozen_string_literal: true
module Workflow::ReaderNodeFieldsUtil
  include Va::Constants
  include Itil::BusinessObject::Fields

  ASSET_FIELDS_WITH_ID_VALUE = [:impact, :ci_type_id]
  INVENTORY_FIELDS_WITH_ID_VALUE = [:device_type_id, :virtualsubtype_id]

  private

  def reader_field_for_lookup_value_placeholder(operator_type = 'reader')
    {
      id: @reader_field_context['id'],
      name: @reader_field_context['name'],
      value: @reader_field_context['label'] || @reader_field_context['value'],
      placeholder_name: "#{@reader_field_context['name']}_value",
      placeholder_value: @reader_field_context['label'],
      visible: false,
      operator_type: operator_type
    }
  end

  def reader_field_for_user_email_placeholder(operator_type = 'reader')
    placeholder_name = itam_reader_field? ? "#{@reader_field_context['label'].to_s.downcase.tr!(' ', '_')}_email" : "#{@reader_field_context['name']}_email"

    {
      id: @reader_field_context['id'],
      name: @reader_field_context['name'],
      value: @reader_field_context['label'] || @reader_field_context['value'],
      placeholder_name: placeholder_name,
      placeholder_value: I18n.t('js_translations.workflow_lookup.reader_placeholder.email_label', label: @reader_field_context['label']),
      visible: false,
      operator_type: operator_type
    }
  end

  def reader_field_with_ui_metadata(operator_type = 'reader')
    reader_field_operatortype = READER_OPERATOR_BY_FIELD_TYPE[reader_field_type] || 'reader'
    is_enhanced_reader_field = !reader_field_operatortype.eql?('reader')
    reader_field_data_without_enhancements(operator_type).
      merge(reader_field_data_enhancements).
      merge(
        is_enhanced_reader_field: is_enhanced_reader_field,
        data_before_enhancements: reader_field_data_without_enhancements
      )
  end

  def reader_field_data_without_enhancements(operator_type = 'reader')
    placeholder_name = ((reader_dropdown_field? || reader_dependent_field?) && !itam_reader_field?) ?
      "#{@reader_field_context['name']}_value" : @reader_field_context['name']

    placeholder_value = reader_lookup_field? ?
                          I18n.t('js_translations.workflow_lookup.reader_placeholder.id_label', label: @reader_field_context['label']) : @reader_field_context['label']

    {
      id:  @reader_field_context['id'],
      name: @reader_field_context['name'],
      value: @reader_field_context['label'] || @reader_field_context['value'],
      visible: @reader_field_context['visible'] || itam_reader_field?.present?,
      field_type: FIELD_TYPE_BY_NAME[reader_field_type_as_integer] || @reader_field_context['type']&.downcase || reader_field_type,
      domtype: 'text',
      operatortype: operator_type,
      source: reader_field_source_name,
      placeholder_name: placeholder_name,
      placeholder_value: placeholder_value
    }
  end

  def reader_field_data_enhancements
    {
      reader_operatortype: READER_OPERATOR_BY_FIELD_TYPE[reader_field_type] || 'reader',
      domtype: READER_DOM_BY_FIELD_TYPE[reader_field_type] || 'text',
      lookup_type: (reader_lookup_field? && reader_field_source_name) ? LOOKUP_READER_NAME_BY_NAME[reader_field_source_name.to_sym] : nil,
      data_url: (reader_lookup_field? && reader_field_source_name) ? READER_LOOKUP_FIELD_DATA_URLS[reader_field_source_name] : nil,
      bo_id: reader_field_source_name.eql?('custom_object') ? @reader_field_context.dig('field_options', 'custom_object_id') : nil,
      field_type: reader_field_type,
      choices: reader_field_choices,
      nested_fields: reader_nested_fields
    }
  end

  def reader_field_type
    return nil unless @reader_field_context['type']
    case @reader_field_context['type'].downcase
    when 'text' then 'custom_text'
    when 'paragraph' then 'custom_paragraph'
    when 'number' then 'custom_number'
    when 'date' then 'custom_date'
    when 'date_time' then 'custom_date'
    when 'auto_complete' then ( reader_lookup_field? && !treat_as_dropdown? ) ? 'custom_lookup_bigint' : 'custom_dropdown'
    when 'relationship' then 'custom_lookup_bigint'
    when 'dropdown' then 'custom_dropdown'
    when 'section' then 'nested_field'
    else @reader_field_context['type'].downcase
    end
  end

  def reader_nested_fields
    return unless reader_dependent_field?
    @reader_field_context['fields'].each_with_object({}) do |nested_field, output|
      name_label = { name: nested_field['name'], label: nested_field['label'] }
      case nested_field['position']
      when 1 then next
      when 2 then output['subcategory'] = name_label
      when 3 then output['items'] = name_label
      end
    end
  end

  def reader_field_choices
    if reader_lookup_field? && reader_field_source_name.eql?('location')
      flatten_reader_field_locations_choices(@reader_field_context['choices'])
    elsif reader_lookup_field? && !treat_as_dropdown?
      [ [ -1, I18n.t('admin.workflow.type_to_search') ] ]
    else
      format_reader_field_choices(@reader_field_context['choices'])
    end
  end

  def format_reader_field_choices(choices)
    return [] if choices.blank?
    return choices unless choices.all? { |c| c.respond_to?(:with_indifferent_access) }
    indifferent_choices = choices.map(&:with_indifferent_access)
    indifferent_choices.prepend(*ANY_NONE_CHOICES) if reader_dependent_field?
    indifferent_choices.each_with_object([]) do |choice_hash, choices_array|
      temp_choice = [ choice_hash['id'], choice_hash['value'] ]
      if choice_hash['nested_options'].present?
        temp_choice.push(
          format_reader_field_choices(choice_hash['nested_options'])
        )
      end
      choices_array.push(temp_choice)
    end
  end

  def flatten_reader_field_locations_choices(location_choices)
    location_choices.each_with_object([]) do |location_choice, output|
      output.push(
        [ location_choice.dig(:metadata, :id).to_s, location_choice.dig(:metadata, :name) ]
      )
      child_locations = location_choice[:children]
      output.concat(flatten_reader_field_locations_choices(child_locations)) if child_locations.present?
    end
  end

  def reader_lookup_field?
    FIELD_OPTIONS_FIELD_TYPE[:auto_complete].eql?(reader_field_type_as_integer) || id_value_asset_field?
  end

  def reader_dropdown_field?
    FIELD_OPTIONS_FIELD_TYPE[:drop_down].eql?(reader_field_type_as_integer)
  end

  def reader_dependent_field?
    [FIELD_OPTIONS_FIELD_TYPE[:dependent_dd], FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]].include?(reader_field_type_as_integer)
  end

  def reader_user_lookup_field?
    %w(requester agent).include?(reader_field_source_name)
  end

  def reader_field_source_name
    source_name(
      @reader_field_context.dig('field_options', 'source_id'),
      @reader_field_context.dig('field_options', 'field_type')
    )
  end

  def reader_field_type_as_integer
    type_int = @reader_field_context.dig('field_options', 'field_type')
    return type_int.to_i if type_int.present?
  end

  def treat_as_dropdown?
    reader_field_source_name.eql?('location') || id_value_asset_field?
  end

  def id_value_asset_field?
    itam_reader_field? && id_value_fields.include?(@reader_field_context['id'])
  end

  def id_value_fields
    Account.current.itam_powered_from_device42? ? INVENTORY_FIELDS_WITH_ID_VALUE : ASSET_FIELDS_WITH_ID_VALUE
  end

  def itam_reader_field?
    Account.current.itam_powered_from_device42? ? @itam_reader_field : @is_asset_reader_field
  end
end
