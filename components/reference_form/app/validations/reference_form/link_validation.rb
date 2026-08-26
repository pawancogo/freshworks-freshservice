# frozen_string_literal: true
module ReferenceForm
  class LinkValidation < ApiValidation
    attr_reader :all_forms, :form_ids

    validates :all_forms, data_type: { rules: 'Boolean' }
    validates :form_ids, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 }}
    validate :validate_link

    def validate_link
      errors.add(:all_forms, message: I18n.t('reference_form.validation.invalid_link_attributes')) if (all_forms == true) && form_ids.present?
    end
  end
end
