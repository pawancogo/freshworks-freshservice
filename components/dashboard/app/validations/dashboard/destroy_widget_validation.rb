# frozen_string_literal: true

module Dashboard
  class DestroyWidgetValidation < ApiValidation
    attr_accessor :id, :widget_type, :type, :_destroy, :action

    validates_presence_of :id
    validates :_destroy, data_type: { rules: 'Boolean' }
    validate :validate_widget
    validate :validate_widget_type, if: -> { widget_id }
    validate :validate_action

    def validate_widget_type
      @errors.add(:widget_type, I18n.t('validation.dashboard.widget.type_error')) unless (Dashboard::Constants::WIDGET_MODULES_BY_TOKEN.keys - Dashboard::Constants::PARENT_WIDGETS).include?(widget_id)
    end

    def validate_action
      @errors.add(:_destroy, I18n.t('validation.dashboard.widget.destroy_action_error')) unless action.eql?(:update)
    end

    def validate_widget
      return if widget_id
      @errors.add(:widget_type, I18n.t('validation.dashboard.widget.type_missing'))
    end

    def widget_id
      # writing this code to support both type and widget_type considering current front end code and deployment process.
      widget_type || type
    end
  end
end
