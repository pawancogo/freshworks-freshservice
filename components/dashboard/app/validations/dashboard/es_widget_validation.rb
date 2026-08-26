# frozen_string_literal: true

module Dashboard
  class EsWidgetValidation < Dashboard::WidgetValidation
    include Dashboard::Helpers::WidgetHelper

    validate :validate_filter
    validates_presence_of :filter_id
    validate :itil_module_privilege_check

    ITIL_MODULES = %w[problem change release]

    def validate_module_type
      module_error unless supported_module_list.include?(module_type)
    end

    def validate_filter
      module_name = MODULE_TYPE_VS_STR_NAME[module_type]
      return unless module_name
      send("#{module_name}_module_filter_validation") if supported_module_list.include?(module_type)
    end

    def ticket_module_filter_validation
      filter_error unless ticket_module_filter_list.include?(filter_id.to_s)
    end

    def onboarding_module_filter_validation
      filter_error unless onboarding_filter_list.include?(filter_id.to_s)
    end

    def offboarding_module_filter_validation
      filter_error unless offboarding_filter_list.include?(filter_id.to_s)
    end

    def journey_module_filter_validation
      filter_error unless journey_filter_list.include?(filter_id.to_s)
    end

    def task_module_filter_validation
      if Account.current.itsm_task_search?
        filter_error unless task_filter_list.include?(filter_id.to_s) || TASK_FILTERS_ID.include?(filter_id)
      else
        filter_error unless TASK_FILTERS_ID.include?(filter_id)
      end
    end

    ITIL_MODULES.each do |module_name|
      define_method "#{module_name}_module_filter_validation"  do
        filter_error unless itil_filter_list(module_name).include?(filter_id.to_s)
      end
    end

    def itil_module_privilege_check
      return unless MODULE_NAME_VS_TYPE.slice(:problem, :change, :release).value?(module_type)
      privilege = "view_#{MODULE_TYPE_VS_NAME[module_type]}s".to_sym
      itil_error unless User.current.privilege?(privilege)
    end

    def filter_error
      @errors.add(:filter_id, I18n.t('validation.dashboard.widget.filter_error', widget_name: widget_name))
    end

    def itil_error
      @errors.add(:module_type, I18n.t('validation.dashboard.widget.itil_error'))
    end
  end
end
