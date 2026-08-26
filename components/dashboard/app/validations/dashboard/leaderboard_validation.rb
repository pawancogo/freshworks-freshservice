# frozen_string_literal: true

module Dashboard
  class LeaderboardValidation < Dashboard::WidgetValidation
    validates_absence_of :filter_id, :group, :category, :sub_filter_id, :threshold_min, :threshold_alert, :color

    def widget_name
      I18n.t('js_translations.agent_dashboard.cards.default.title.leader_board')
    end

    def widget_id
      WIDGET_MODULE_TOKEN_BY_NAME['leaderboard']
    end

    def validate_module_type
      module_error unless MODULE_NAME_VS_TYPE[:other].eql?(module_type)
    end
  end
end
