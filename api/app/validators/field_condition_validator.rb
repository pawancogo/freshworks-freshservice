# frozen_string_literal: true
class FieldConditionValidator < ActiveModel::EachValidator
  include FieldValidationHelper
  SUPPORTED_FIELD_TYPE = [:custom_dropdown, :custom_lookup_bigint, :custom_multi_lookup, :custom_multi_select_dropdown]

  def validate(record)
    attributes.each do |attribute|
      @values = record.read_attribute_for_validation(attribute)
      next if record.errors[attribute].present? || (@values.nil? && options[attribute][:allow_nil]) || (@values.blank? && options[:allow_blank]) || @values[:data].blank?
      construct_field(record)
      reset_attr_accessors
      assign_options(attribute)
      @custom_fields = proc_to_object(@validatable_custom_fields)
      validate_custom_fields(record, attribute)
    end
    handle_unsupported_fields(record)
  end

  private

  def validate_custom_fields(record, attribute)
    all_custom_fields = @custom_fields
    all_custom_fields.concat(@custom_fields.select(&:has_section?).map(&:fields).flatten)
    all_custom_fields.each  do |custom_field|
      next unless SUPPORTED_FIELD_TYPE.include?(custom_field.field_type)
      field_name = custom_field.name.to_sym
      field_id = custom_field.id
      value = @c_hash.dig(field_id)
      next unless value.present?
      operator_validation(record, options[attribute][:operator], custom_field)
      validate_each(record, custom_field, value) if record.errors[field_name].blank?
      @c_hash[field_id][:validated] = true
    end
  end

  def construct_field(record)
    @c_hash = ActiveSupport::HashWithIndifferentAccess.new
    @values['data'].each_with_object(@c_hash) do |f, result|
       f.slice!(:field, :value, :operator)
       record.errors.add(:invaild_input, I18n.t('js_translations.employee_onboarding.errors.unsupported_input')) if ([:field, :value, :operator] - f.symbolize_keys.keys).any?
       result[f[:field]] = { "value": f[:value], "operator": f[:operator]}
     end
    @c_hash
   end

  def validate_each(record, attribute, _values)
    method = method_name attribute
    if respond_to?(method, true)
      send(method, record, attribute, _values)
    else
      NewRelic::Agent.notice_error(StandardError.new("Validation Method #{method} is not present for the #{attribute.field_type} - #{attribute.name} - #{attribute.class}"))
    end
  end

  def validate_custom_dropdown(record, field, _values)
    CustomConditionValidator.new(options.merge(attributes: field.name.to_sym, in: field.choices_list, value: _values[:value])).validate(record)
  end
  alias_method :validate_custom_multi_select_dropdown, :validate_custom_dropdown


  def validate_custom_dropdown_dependent(record, field, _values) # only first level validation added
    CustomConditionValidator.new(options.merge(attributes: field.name.to_sym, in: field.nested_choices.keys, value: _values[:value])).validate(record)
  end

  def validate_custom_lookup_bigint(record, field, _values) # need to add one validation here for conditions. will add when the changes are implemented in lookup_fields
    input_ids = _values[:value].map(&:to_i)
    choice_ids = field.data_source.to_s.starts_with?('bo_') ?
      bo_choice_ids(field.data_source, input_ids) :
      Account.current.safe_send(ACCOUNT_ASSOCIATIONS_BY_KEY[field.data_source]).where(id: input_ids).ids
    CustomConditionValidator.new(options.merge(attributes: field.name.to_sym, in: choice_ids, value: input_ids)).validate(record)
  end
  alias_method :validate_custom_multi_lookup, :validate_custom_lookup_bigint

  def handle_unsupported_fields(record)
    return if @values[:data].blank?
    @c_hash.keys.each { |key|  record.errors.add(key, I18n.t('js_translations.employee_onboarding.errors.field_not_present', field_id: key.to_s )) if @c_hash[key][:validated].blank? }
   end

  def operator_validation(record, operators, field)
    record.errors.add(field.name.to_sym, I18n.t('js_translations.employee_onboarding.errors.unsupported_operator', operator: @c_hash[field.id][:operator])) if operators.exclude?(@c_hash[field.id][:operator].to_sym)
   end

  def bo_choice_ids(bo_data_source, input_ids)
    bo_id = bo_data_source.split('_').last.to_i
    bo = Account.current.business_objects.find_by(id: bo_id)
    return [] if bo.blank?

    response = Lego::LegoRecord.where(bo.lego_entity_id, {bo_display_id: input_ids, page_size: Itil::BusinessObject::BoConstants::RECORD_PAGE_COUNT})
    return [] if !response.is_a?(LegoRecords)

    response.data.each_with_object([]) do |record, choices|
      choices << record.data[:bo_display_id]
    end
  end
end
