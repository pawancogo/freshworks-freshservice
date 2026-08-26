# frozen_string_literal: true
module ServiceCatalog
  class ReferenceHashValidator
    ALLOWED_KEYS = %w[field_id form_id].freeze

    def initialize(reference, errors)
      @reference = reference
      @errors = errors
    end

    def valid?
      @errors.add(:custom_fields, I18n.t('catalog.category.item.invalid_reference_type')) and return false if @reference.is_a?(Array)
      return true if @reference.nil?
      # Check for unexpected keys
      extra_keys = @reference.keys - ALLOWED_KEYS
      @errors.add(:custom_fields, I18n.t('catalog.category.item.invalid_reference_object_keys', keys: extra_keys.join(','))) if extra_keys.any?
      @errors.add(:custom_fields, I18n.t('catalog.category.item.invalid_reference_field_id')) if @reference['field_id'].present? && !@reference['field_id'].is_a?(String)
      @errors.add(:custom_fields, I18n.t('catalog.category.item.invalid_reference_form_id')) if @reference['form_id'].present? && !@reference['form_id'].is_a?(String)
      return true
    end
  end
end
