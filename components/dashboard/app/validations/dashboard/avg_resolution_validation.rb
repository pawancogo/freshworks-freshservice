# frozen_string_literal: true

module Dashboard
  class AvgResolutionValidation < Dashboard::FreshvisualValidation
    def widget_name
      I18n.t('js_translations.agent_dashboard.cards.default.title.avg_resolution')
    end

    def widget_id
      WIDGET_MODULE_TOKEN_BY_NAME['avg_resolution']
    end
  end
end
