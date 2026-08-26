# frozen_string_literal: true
class ItilMandatoryFieldsValidation < ApiValidation
  DEFAULT_VISIBLE_FIELDS_FOR_SCOPE = %w(default_requester default_subject default_description).freeze
  attr_reader :item, :mod, :br_unmandate_list, :mod_link

  def initialize(item, mod, br_unmandate_list, mod_link)
    @item = item
    @mod = mod
    @br_unmandate_list = br_unmandate_list
    @mod_link = mod_link
  end

  validate :validate_mandatory_fields

  private

  def validate_mandatory_fields
    select_validatable_fields_from_cache.each do |field|
      break if errors.present?
      field_value = get_value(field.field_name)
      if field_value.blank?
        construct_mandatory_fields_error
      elsif Itil::CustomFormField::ALL_NESTED_FIELDS.include?(field.field_type)
        sub_picklist_values = get_sub_picklist_values(get_picklist_values(field), field_value)
        nested_fields_validation(field, sub_picklist_values) if sub_picklist_values.present?
      end
    end
  end

  def get_value(field_name)
    item.field_value(field_name)
  end

  def nested_fields_validation(field, subpicklist_values)
    field.nested_fields.each do |nested_field|
      break if errors.present?
      nested_field_value = get_value(nested_field.name)
      if nested_field_value.nil?
        construct_mandatory_fields_error
      elsif nested_field.level <= 2
        sub_picklist_values = get_sub_picklist_values(subpicklist_values, nested_field_value)
        break if sub_picklist_values.blank?
      end
    end
  end

  def get_picklist_values(field)
    field.category_field? ? Account.current.category_picklist_values : field.picklist_values
  end

  def get_sub_picklist_values(picklist_values, field_value)
    picklist_value = picklist_values.detect { |picklist| picklist.value.eql?(field_value) }
    picklist_value&.sub_picklist_values
  end

  def select_validatable_fields_from_cache
    @itil_fields ||= begin
      item.workspace.public_send("#{mod}_fields_from_cache").select { |field| mandatory_field_check(field) }
    end
  end

  def mandatory_field_check(field)
    (field.required || field.required_for_closure) && DEFAULT_VISIBLE_FIELDS_FOR_SCOPE.exclude?(field.field_type) && br_unmandate_list&.exclude?(field.field_name)
  end

  def construct_mandatory_fields_error
    errors.add(:mandatory_fields_violation, message: I18n.t('itil.mandatory_field_message', mod_link: mod_link, mod: mod.camelize))
  end
end
