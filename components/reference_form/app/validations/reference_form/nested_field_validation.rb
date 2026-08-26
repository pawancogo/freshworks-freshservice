# frozen_string_literal: true
module ReferenceForm
  class NestedFieldValidation < ReferenceForm::FieldValidation
    CUSTOM_FIELD_TYPES = %w(nested_field)
  end
end
