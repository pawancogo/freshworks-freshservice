# frozen_string_literal: true
class BusinessRules::ServiceRequestDropdownHandler < BusinessRules::BaseDropdownHandler
  include BusinessRules::Helper::RequestedItemFieldHelper

  def dd_field_type(field_name, mod_obj)
    fld = mod_field(field_name, mod_obj)

    case
    when fld.multi_lookup_field?
      DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup]
    when fld.lookup_field?
      DROPDOWN_FIELD_TYPES_BY_VALUE[:lookup]
    when fld.multi_select_field?
      DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_dropdown]
    when fld.dependent?
      DROPDOWN_FIELD_TYPES_BY_VALUE[:nested_dropdown]
    else
      DROPDOWN_FIELD_TYPES_BY_VALUE[:dropdown]
    end
  end

  private

  def dropdown_value(field_name, mod_obj)
    val = mod_obj.custom_field_values.dig(field_name)
    return if val.blank?

    fld = mod_field(field_name, mod_obj)

    choice = raw_choices_for_field(fld).detect { |c| c[:value].eql?(val) }
    return if choice.blank?

    choice[:id]
  end

  def nested_dropdown_value(field_name, mod_obj)
    fld = mod_field(field_name, mod_obj)

    val = mod_obj.custom_field_values.dig(field_name)
    return {} if val.blank?

    choice = raw_choices_for_nested_field(fld).detect { |c| c[:value].eql?(val) }
    return {} if choice.blank?

    ret_val = { 1 => choice[:id] }

    fld.nested_fields.each_with_object(ret_val) do |nl, o|
      val = mod_obj.custom_field_values.dig(nl.name)
      return o if val.blank?

      choice = choice[:nested_options].detect { |c| c[:value].eql?(val) }
      return o if choice.blank?

      o[nl.level] = choice[:id]
    end

    ret_val
  end

  def multiselect_dropdown_value(field_name, mod_obj)
    val = mod_obj.custom_field_values.dig(field_name)
    return [] if val.blank?

    val.map { |c| c[:id] }
  end

  def lookup_value(field_name, mod_obj)
    val = mod_obj.custom_field_values.dig(field_name)
    return if val.blank?

    val[:id].to_i
  end

  def multiselect_lookup_value(field_name, mod_obj)
    val = mod_obj.custom_field_values.dig(field_name)
    return [] if val.blank?

    val.map { |c| c[:id].to_i }
  end

  def mod_field(name, mod_obj)
    requested_item_field(name, mod_obj)
  end

  def raw_choices_for_field(fld)
    fld.catalog_picklist_value_from_cache
  end
  alias_method :raw_choices_for_nested_field, :raw_choices_for_field
end
