# frozen_string_literal: true
module Dashboard
  class ApprovalValidation < Dashboard::WidgetValidation
    def widget_name
      I18n.t('js_translations.agent_dashboard.cards.default.title.achievements')
    end

    def widget_id
      WIDGET_MODULE_TOKEN_BY_NAME['approval']
    end
  end
end
