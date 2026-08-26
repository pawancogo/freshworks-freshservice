# frozen_string_literal: true
class BusinessRules::BaseDropdownHandler
  include BusinessRules::Constants

  def initialize(entity)
    @entity = entity
  end

  def dd_value(field_name, field_type, mod_obj)
    safe_send("#{dd_type(field_type)}_value", field_name, mod_obj)
  end

  def configured_dd_value?(actual_value, config_values, field_type, property)
    safe_send("configured_#{dd_type(field_type)}_value?", actual_value, config_values, property)
  end

  def reconcile_choices(field_type, list, other_list)
    safe_send("reconcile_#{dd_type(field_type)}_choices", list, other_list)
  end

  # To be overridden in the corresponding module handler
  def dd_field_type(field_name)
    DROPDOWN_FIELD_TYPES_BY_VALUE[:dropdown] # default type
  end

  private

  def dropdown_value(field_name, mod_obj)
    val = mod_obj.field_value(field_name)
    return if val.blank?

    fld = mod_field(field_name)

    key = fld.is_default_field? ? :id : :value

    choice = raw_choices_for_field(fld).detect { |c| c[key].eql?(val) }
    return if choice.blank?

    choice[:display_id] || choice[:id]
  end

  def nested_dropdown_value(field_name, mod_obj)
    fld = mod_field(field_name)

    val = mod_obj.field_value(field_name)
    return {} if val.blank?

    choice = raw_choices_for_nested_field(fld).detect { |c| c[:value].eql?(val) }
    return {} if choice.blank?

    ret_val = { 1 => choice[:display_id] }

    fld.nested_levels.each_with_object(ret_val) do |nl, o|
      val = mod_obj.field_value(nl[:name])
      return o if val.blank?

      choice = choice[:nested_options].detect { |c| c[:value].eql?(val) }
      return o if choice.blank?

      o[nl[:level]] = choice[:display_id]
    end

    ret_val
  end

  def multiselect_dropdown_value(field_name, mod_obj)
    val = mod_obj.field_value(field_name, :value)
    return [] if val.blank?

    choices = raw_choices_for_field(mod_field(field_name)).select { |c| val.include?(c[:value]) }

    choices.map { |c| c[:display_id] }
  end

  def lookup_value(field_name, mod_obj)
    mod_obj.field_value(field_name, :id)
  end

  def multiselect_lookup_value(field_name, mod_obj)
    mod_obj.field_value(field_name, :id)
  end

  def configured_dropdown_value?(actual_value, config_values, property)
    return handle_blank_value(property) if actual_value.blank?

    config_values.include?(actual_value)
  end

  def configured_nested_dropdown_value?(actual_value, config_values, property)
    (1..3).each do |level|
      current_val = actual_value[level]
      return handle_blank_value(property) if current_val.blank?

      matched_option = config_values.detect { |i| i[nested_dropdown_choice_key].eql?(current_val) }

      valid_lvl_value, remove_action_hard_return = configured_level_value?(matched_option, property)

      return valid_lvl_value if remove_action_hard_return

      return false unless valid_lvl_value

      config_values = matched_option['nested_options'] || []
    end

    true
  end

  def configured_multiselect_dropdown_value?(actual_value, config_values, property)
    return handle_blank_value(property) if actual_value.blank?

    return (actual_value - config_values).blank? if property.eql?(:populate)

    (actual_value & config_values).present?
  end

  def configured_lookup_value?(actual_value, config_values, property)
    return handle_blank_value(property) if actual_value.blank?

    config_values.include?(actual_value)
  end

  def configured_multiselect_lookup_value?(actual_value, config_values, property)
    return handle_blank_value(property) if actual_value.blank?

    return (actual_value - config_values).blank? if property.eql?(:populate)

    (actual_value & config_values).present?
  end

  def reconcile_dropdown_choices(list, other_list)
    list | other_list
  end

  def reconcile_nested_dropdown_choices(list, other_list)
    return list || [] if other_list.blank?
    return other_list || [] if list.blank?

    recursive_reconcile(list, other_list)
  end

  def recursive_reconcile(list, other_list)
    return if other_list.blank?

    new_choices = []

    other_list.each do |olc|
      lc = list.detect { |c| c[nested_dropdown_choice_key].eql?(olc[nested_dropdown_choice_key]) }

      if lc.blank?
        new_choices << olc
        next
      end

      recursive_reconcile(lc['nested_options'] || [], olc['nested_options'] || [])
    end

    list.concat(new_choices)
  end

  def reconcile_multiselect_dropdown_choices(list, other_list)
    list | other_list
  end
  alias_method :reconcile_multiselect_lookup_choices, :reconcile_multiselect_dropdown_choices

  def reconcile_lookup_choices(list, other_list)
    list | other_list
  end

  def handle_blank_value(property)
    property.eql?(:populate) ? true : false
  end

  # returns two boolean checks: [<is the level value valid?>, <hard return due to a remove property edge case?>]
  def configured_level_value?(matched_option, property)
    # populate property cases

    return [matched_option.present?, false] if property.eql?(:populate)

    # remove property cases

    # if the field value is not configured, return false and hard return
    return [false, true] unless matched_option.present?

    # check if this is the last configured level value, return true and hard return
    return [true, true] unless matched_option['nested_options'].present?

    [true, false]
  end

  # To be overridden in the corresponding module handler
  def mod_field(name)
  end

  # To be overridden in the corresponding module handler
  def raw_choices_for_nested_field(fld)
  end

  # To be overridden in the corresponding module handler
  def raw_choices_for_field(fld)
  end

  def dd_type(field_type)
    DROPDOWN_FIELD_TYPES[field_type]
  end

  def nested_dropdown_choice_key
    'display_id'
  end
end
