# frozen_string_literal: true

module Dashboard
  class AgentAvailabilityValidation < Dashboard::WidgetValidation
    include Dashboard::Helpers::WidgetHelper

    validates_absence_of :filter_id, :category, :sub_filter_id, :threshold_min, :threshold_alert, :color
    validate :validate_group

    def widget_name
      I18n.t('js_translations.agent_dashboard.cards.default.title.agent_availability')
    end

    def widget_id
      WIDGET_MODULE_TOKEN_BY_NAME['agent_availability']
    end

    def validate_module_type
      module_error unless MODULE_NAME_VS_TYPE[:other].eql?(module_type) or module_type.nil?
    end

    def validate_group
      group_error unless group_list.include?(group.to_i)
    end

    def group_error
      @errors.add(:group, I18n.t('validation.dashboard.widget.group_error', widget_name: widget_name))
    end
  end
end
