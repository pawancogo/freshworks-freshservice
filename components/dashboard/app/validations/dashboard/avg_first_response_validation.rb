# frozen_string_literal: true

module Dashboard
  class AvgFirstResponseValidation < Dashboard::FreshvisualValidation
    def widget_name
      I18n.t('js_translations.agent_dashboard.cards.default.title.avg_first_response')
    end

    def widget_id
      WIDGET_MODULE_TOKEN_BY_NAME['avg_first_response']
    end
  end
end
