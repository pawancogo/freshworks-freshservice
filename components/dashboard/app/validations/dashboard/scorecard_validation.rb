# frozen_string_literal: true

module Dashboard
  class ScorecardValidation < Dashboard::EsWidgetValidation
    validates :threshold_min, custom_numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
    validates :threshold_alert, custom_numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
    validate :validate_color_class, if: -> { color }
    validate :validate_critical_value, if: -> { threshold_min.is_a?(Integer) && threshold_alert.is_a?(Integer) }
    validates_absence_of :group, :category
    validate :validate_sub_filter

    def widget_name
      I18n.t('js_translations.agent_dashboard.cards.default.title.score_cards')
    end

    def widget_id
      WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
    end

    def supported_module_list
      MODULE_NAME_VS_TYPE.slice(:ticket, :problem, :change, :release, :task, :onboarding, :offboarding, :journey).values
    end

    def validate_sub_filter
      task_module_sub_filter_id_validation if MODULE_NAME_VS_TYPE[:task].eql?(module_type)
    end

    def task_module_sub_filter_id_validation
      # Skip validation for other task filters than my tasks cause they dont support sub filters
      return true if Account.current.itsm_task_search? && %w(my_tasks mytasks).exclude?(filter_id)
      sub_filter_error unless TASK_TYPE_VS_NAME.key?((Integer(sub_filter_id) rescue nil))
    end

    def validate_color_class
      color_error unless SCORE_CARD_COLOR_CLASS_NAMES.include?(color)
    end

    def validate_critical_value
      critical_value_error if threshold_alert >= threshold_min
    end

    def color_error
      errors.add(:color, I18n.t('validation.dashboard.widget.invalid_color'))
    end

    def critical_value_error
      # threshold_min corresponds to critical value.
      errors.add(:threshold_min, I18n.t('validation.dashboard.widget.invalid_critical_value'))
    end

    def sub_filter_error
      @errors.add(:sub_filter_id, I18n.t('validation.dashboard.widget.sub_filter_error'))
    end
  end
end
