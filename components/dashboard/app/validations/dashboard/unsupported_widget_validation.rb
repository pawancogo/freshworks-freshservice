# frozen_string_literal: true

module Dashboard
  class UnsupportedWidgetValidation < ApiValidation
    validate :validate_type

    def validate_type
      @errors.add(:type, I18n.t('validation.dashboard.widget.type_error'))
    end
  end
end
