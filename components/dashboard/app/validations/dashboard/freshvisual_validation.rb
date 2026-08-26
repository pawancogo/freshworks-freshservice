# frozen_string_literal: true

module Dashboard
  class FreshvisualValidation < Dashboard::WidgetValidation
    include Dashboard::Helpers::WidgetHelper

    validates_absence_of :filter_id, :category, :sub_filter_id, :threshold_min, :threshold_alert, :color
    validate :validate_group

    def validate_group
      group_error unless my_group_list.include?(group.to_i)
    end

    def validate_module_type
      module_error unless MODULE_NAME_VS_TYPE[:other].eql?(module_type)
    end

    def group_error
      @errors.add(:group, I18n.t('validation.dashboard.widget.group_error', widget_name: widget_name))
    end
  end
end
