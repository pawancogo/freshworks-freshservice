# frozen_string_literal: true
class BusinessRules::TicketDropdownHandler < BusinessRules::BaseDropdownHandler
  LOOKUP_FIELD_NAMES = %w(responder_id group_id department_id)

  def dd_field_type(field_name)
    fld = mod_field(field_name)
    case
    when LOOKUP_FIELD_NAMES.include?(field_name) || fld.lookup_field?
      DROPDOWN_FIELD_TYPES_BY_VALUE[:lookup]
    when fld.multi_lookup_field?
      DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup]
    when fld.multi_select_field?
      DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_dropdown]
    when fld.nested_field? || fld.category_field?
      DROPDOWN_FIELD_TYPES_BY_VALUE[:nested_dropdown]
    else
      DROPDOWN_FIELD_TYPES_BY_VALUE[:dropdown]
    end
  end

  private

  def mod_field(name)
    Account.current.ticket_fields_from_cache.detect { |f| f.name.eql?(name) && f.workspace_id.in?([@entity.workspace_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }
  end

  def raw_choices_for_nested_field(fld)
    fld.category_field? ? Account.current.shared_picklist_value_from_cache : fld.ticket_picklist_value_from_cache
  end

  def raw_choices_for_field(fld)
    fld.is_default_field? ? fld.api_choices : fld.ticket_picklist_value_from_cache
  end
end
