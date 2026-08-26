# frozen_string_literal: true

module Dashboard
  class SlaValidation < Dashboard::FreshvisualValidation
    def widget_name
      I18n.t('js_translations.agent_dashboard.cards.default.title.sla')
    end

    def widget_id
      WIDGET_MODULE_TOKEN_BY_NAME['sla']
    end
  end
end
