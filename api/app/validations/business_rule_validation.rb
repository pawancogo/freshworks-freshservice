# frozen_string_literal: true
class BusinessRuleValidation < ApiValidation
  include BusinessRules::Constants

  attr_accessor :name, :description, :module_type, :user_type, :form_type, :rule_type, :condition_data, :action_data, :flags, :item_id, :state

  validates :name, required: true, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }

  validates :description, custom_length: { maximum: MAX_LENGTH_DESC }

  validates :module_type, required: true, custom_inclusion: { in: MODULE_TYPES }

  validates :user_type, required: true, custom_inclusion: { in: USER_TYPES }

  validates :state, required: true, custom_inclusion: { in: STATES }

  validates :item_id, allow_blank: true, numericality: { only_integer: true }

  validates :form_type, required: true, custom_inclusion: { in: FORM_TYPES }

  validates :rule_type, required: true, custom_inclusion: { in: RULE_TYPES }

  validates :condition_data, required: true, allow_blank: false

  validates :action_data, required: true, allow_blank: false

  validate :validate_condition_data_formula_field_usage, :validate_action_data_formula_field_usage, if: -> { service_request_module? }

  private

  def service_request_module?
    Account.current.itsm_sr_new_fields? && module_type == 'service_request' && item_id.present? && Account.current.features_included?(:formula_attachment_fields)
  end

  def validate_condition_data_formula_field_usage
    return if condition_data.blank?
    field_names = extract_field_names_from_conditions
    return if field_names.empty?
    formula_fields_exist = validate_formula_fields_exist_in_item(field_names)
    return unless formula_fields_exist
    message_action = action_data.to_h.dig('action')&.first&.dig('property').eql?('message')
    return if message_action.present?
    errors.add(:base, :incompatible_field, message: I18n.t('js_translations.business_rules.error_messages.formula_field_in_conditions'))
  end

  def extract_field_names_from_conditions
    condition_data.to_h.each_with_object([]) do |(_, conditions), result|
      next unless conditions.is_a?(Array)
      conditions.each do |condition|
        next unless condition.is_a?(Hash) && condition['evaluate_on'] == 'service_request'
        field_name = condition['name']
        result << field_name.to_s if field_name.present?
      end
    end.uniq
  end

  def validate_formula_fields_exist_in_item(field_names)
    set_formula_field_names
    return if @formula_field_names.empty?
    return true if field_names.any? { |name| @formula_field_names.include?(name) }
  end

  def load_item(item_id)
    @item ||= Account.current.catalog_items.find_by(id: item_id)
  end

  def set_formula_field_names
    return unless @formula_field_names.nil?
    @formula_field_names = []
    item = load_item(item_id)
    return unless item
    @formula_field_names = item.flat_fields.filter_map { |field| field.name if field.formula_field? }
  end

  def validate_action_data_formula_field_usage
    actions = action_data.to_h.dig('action')
    return unless actions.is_a?(Array)
    set_formula_field_names
    return if @formula_field_names.empty?
    actions.each do |action|
      next unless action.is_a?(Hash)
      next if action['property'].in?(%w[show hide message])
      action_name = Array(action['name'])
      next unless action_name.any? { |name| @formula_field_names.include?(name.to_s) }
      errors.add(:base, :incompatible_field, message: I18n.t('js_translations.business_rules.error_messages.formula_field_in_actions'))
    end
  end
end
