# frozen_string_literal: true

module Dashboard
  class PiechartValidation < Dashboard::BarchartValidation
    def widget_name
      I18n.t('js_translations.agent_dashboard.cards.default.title.pie_charts')
    end

    def widget_id
      WIDGET_MODULE_TOKEN_BY_NAME['piechart']
    end
  end
end
