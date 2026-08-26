# frozen_string_literal: true
class EmployeeOnboarding::KitValidation < ApiValidation
  CHECK_PARAMS_SET_FIELDS = ['conditions'].freeze
  attr_reader :name, :actor_id, :items, :conditions

  validates :name, data_type: {rules: String}, required: { allow_nil: false, message: :missing_field}, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }

  validates :actor_id, data_type: {rules: Integer}, required: { allow_nil: false, message: :missing_field}, custom_inclusion: { in: proc { Account.current.employee_onboarding_form.active_actor_ids } }

  validates :conditions, field_condition: {conditions: {
    validatable_custom_fields: proc { Account.current.employee_onboarding_form.actor_form.active_fields },
    required_attribute: :required,
    field_options: :field_options,
    operator: [:includes, :does_not_include]
    }
  }
  validate :validate_items

  def initialize(kit_params)
    super(kit_params)
  end

  def validate_items
    items_array = []
    items.inject(items_array) { |result, item|result << item['id'].to_i if item.present? } if items
    errors.add(:items, I18n.t('js_translations.employee_onboarding.errors.empty_kit_items')) && return if items_array.blank?
    errors.add(:items, I18n.t('js_translations.employee_onboarding.errors.items_limit_reached')) && return if items_array.count > FormService::EmpOnboardingConstants::ITEM_LIMIT
    result = catalog_item_scoper.where(id: items_array).ids # here values will be sanitized and only unique elements will be returned
    errors.add(:invalid_items, I18n.t('js_translations.employee_onboarding.errors.item_not_present')) if (items_array - result).any?
  end

  private

  def attributes_to_be_stripped # need to check one coz it only strips the first level fields
    FormService::EmpOnboardingConstants::KIT_INPUT_FIELDS
  end

  def catalog_item_scoper
    Account.current.catalog_items.active.visible
  end
end
