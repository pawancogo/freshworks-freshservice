# frozen_string_literal: true

module Va::AutomationHelper
  include Va::Constants
  def add_multi_select_filters(filter_hash)
    msf = Workspace.current.ticket_multi_select_fields_from_cache(exclude_archived: true)
    return filter_hash unless msf.present?
    msf.each do |_name, field|
      filter_hash.push({
        id: field.id,
        name: field.prefered_ff_col,
        value: field.label,
        field_type: field.field_type,
        domtype: 'multiple_select',
        choices: field.ws_picklist_values.collect { |c| [c.display_id, c.value ] },
        operatortype: CF_OPERATOR_TYPES.fetch(field.field_type, 'text')
      })
    end
    end

  def add_multiselect_actions(action_hash)
    msf = Workspace.current.ticket_multi_select_fields_from_cache(exclude_archived: true)
    return action_hash unless msf.present?
    msf.each do |_name, field|
      action_hash.push({
        id: field.id,
        name: field.prefered_ff_col,
        field_type: field.field_type,
        value: t('set_field_label_as', custom_field_name: field.label),
        domtype: 'multiple_select',
        choices: field.ws_picklist_values.collect { |c| [c.display_id, c.value] },
        action: 'set_custom_field',
        handler: field.field_type,
        setter: 'update_to_ms',
        unique_action: true
      })
    end
   end

  def add_lookup_filters(filter_hsh)
    return filter_hsh if lookup_fields.blank?
    lookup_fields.each do |field|
      filter_hsh.push({
                        id: field.id,
                        name: field.prefered_ff_col,
                        value: RailsFullSanitizer.sanitize(field.label),
                        field_type: field.field_type,
                        domtype: 'autocompelete_select',
                        choices: [],
                        operatortype: CF_OPERATOR_TYPES[field.field_type],
                        data_url: LookupFields::Constants::LOOKUP_LINK,
                        getter: 'lookup_fields',
                        field_name: field.field_name,
                        module_name: 'ticket',
                        multiple: true,
                        init_selection: action.eql?(:edit) ? lookup_meta_data(filter_data, field) : [],
                        data_source: LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]
      })
    end
  end

  def add_lookup_actions(action_hsh)
    return action_hsh if lookup_fields.blank?
    lookup_fields.each do |field|
      action_hsh.push({
                        id: field.id,
                        name: field.lookup_field? ? field.field_name : field.prefered_ff_col,
                        field_type: field.field_type,
                        value: I18n.t('set_field_label_as', custom_field_name: RailsFullSanitizer.sanitize(field.label)),
                        domtype: 'autocompelete_select',
                        choices: [],
                        action: 'set_custom_field',
                        handler: field.field_type,
                        setter: field.lookup_field? ? 'update_to_lf' : 'update_to_ms',
                        data_url: LookupFields::Constants::LOOKUP_LINK,
                        field_name: field.field_name,
                        unique_action: true,
                        module_name: 'ticket',
                        multiple: field.multi_lookup_field?,
                        init_selection: action.eql?(:edit) ? lookup_meta_data(action_data, field) : [],
                        data_source: LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]
      })
    end
  end

  def lookup_meta_data(rule, field)
    rule_value = rule.collect { |rule| rule[:value] if all_lookup_field?(rule, field) }.flatten.compact.uniq
    return [] if rule_value.blank?
    WorkspaceStrategies::Helpers::AutomationMethods.fetch('resolve_lookup_values', field, rule_value)
  end

  def lookup_fields
    @lookup_fields ||= Workspace.current.active_ticket_fields_from_cache.select { |field| field.all_lookup_field? && !field.deleted }
  end

  private

  def all_lookup_field?(rule, field)
    rule.is_a?(Hash) && (rule[:name] && (rule[:name] == field.prefered_ff_col || rule[:name] == field.field_name)) && (rule[:field_type] && Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(rule[:field_type]))
  end

  def filter_data
    @obj.filter_data.is_a?(Hash) ? @obj.filter_data[:actual_data] : @obj.filter_data
  end

  def action_data
    @obj&.action_data || @va_rule.action_data
  end
end
