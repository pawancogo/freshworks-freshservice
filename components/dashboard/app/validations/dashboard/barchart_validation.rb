# frozen_string_literal: true

module Dashboard
  class BarchartValidation < Dashboard::EsWidgetValidation
    validates_absence_of :group, :sub_filter_id, :threshold_min, :threshold_alert, :color
    validate :validate_category
    validates_presence_of :category

    def widget_name
      I18n.t('js_translations.agent_dashboard.cards.default.title.bar_charts')
    end

    def widget_id
      WIDGET_MODULE_TOKEN_BY_NAME['barchart']
    end

    def validate_category
      module_name = MODULE_TYPE_VS_STR_NAME[module_type]
      return if module_name.nil? || !supported_module_list.include?(module_type)
      if module_name.eql?('task')
        return if !Account.current.itsm_task_search?
        categories = task_category_list(filter_id)
      else
        categories = category_list(module_name)
      end
      category_error unless categories.include?(category)
    end

    def supported_module_list
      MODULE_NAME_VS_TYPE.slice(:ticket, :problem, :change, :release, :task, :onboarding, :offboarding, :journey).values
    end

    def category_error
      @errors.add(:category, I18n.t('validation.dashboard.widget.category_error', widget_name: widget_name))
    end
  end
end
