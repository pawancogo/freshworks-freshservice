# frozen_string_literal: true

module Dashboard::Widgets
  module CommonMethods
    include Dashboard::Constants

    UNASSIGNED_GROUP_BY = %w[responder_id group_id owner_id parent_owner_id parent_group_id].deep_freeze
    UNASSIGNED_FIELD_LABEL_KEY = 'helpdesk.dashboard.summary.unassigned_field_label'

    def preview
      fetch_count.to_h || nil
    end

    def result
      fetch_result
    end

    def self.ticket?(module_type)
      module_type == MODULE_NAME_VS_TYPE[:ticket]
    end

    def self.get_group_by_field(option, dropdown, module_type, module_name, es_group_by = false)
      case option
      when 'department'
        return 'department_id' if es_group_by
        group_by = (ticket?(module_type) ? TicketConstants::DEPARTMENT_ID_COLUMN.to_s : "itil_#{module_name.pluralize}.department_id")
      when 'group'
        group_by = 'group_id'
      when 'agent'
        group_by = (ticket?(module_type) ? 'responder_id' : 'owner_id')
      else
        if module_name != 'task' && dropdown.is_dropdown_or_nested_field?
          return group_by = dropdown.prefered_col_name if es_group_by
          return (ticket?(module_type) ? "helpdesk_ticket_additional_data.#{dropdown.prefered_ff_col}" : "itil_#{module_name}_additional_data.#{dropdown.column_name}") if dropdown.try(:global_field?)
          group_by = (ticket?(module_type) ? "flexifields.#{dropdown.column_name}" : "itil_#{module_name}_cust_fields.#{dropdown.column_name}")
        elsif Account.current.itsm_task_search? && module_name == 'task' && dropdown.try(:custom?) && dropdown.dropdown_field?
          return "#{dropdown.column_name}"
        elsif dropdown.lookup_field? && (ticket?(module_type) || module_type == MODULE_NAME_VS_TYPE[:change])
          return group_by = 'custom_multi_select_dropdown_with_tags' if es_group_by
          group_by = safe_send("get_#{module_name}_lookup_group_by", dropdown)
        else
          group_by = option
        end
      end
      group_by
    end

    def self.get_unassigned_label(group_by, label)
      unassigned_field_label_available = I18n.exists?(
        UNASSIGNED_FIELD_LABEL_KEY,
        locale: I18n.locale,
        fallback: false
      )
      if UNASSIGNED_GROUP_BY.include?(group_by)
        I18n.t('helpdesk.dashboard.summary.unassigned')
      elsif unassigned_field_label_available
        I18n.t(UNASSIGNED_FIELD_LABEL_KEY, label: label, fallback: false)
      else
        "#{I18n.t('plain_no')} #{label}"
      end
    end

    def self.reorder_agent_choices(choices)
      deactivated_suffix = "(#{I18n.t("js_translations.deactivation.deactivated")})"
      active_agents, deactivated_agents = choices.partition { |_, v| !v.end_with?(deactivated_suffix) }
      active_sorted = active_agents.sort_by { |_, v| v.downcase }
      active_sorted.to_h.merge(deactivated_agents.to_h)
    end

    private

    def get_journey_category_label(trend)
      if trend[:sub_module_type].eql?(JOURNEY_ACTIVITY_TYPE)
        category_label = get_jny_activity_category_label(trend[:category])
      else
        category_label = trend[:category].eql?('requester_id') ? I18n.t('journeys.fields.requester') : (trend[:category].eql?('owner_id') ? I18n.t('journeys.fields.owner') : I18n.t("journeys.fields.#{trend[:category]}"))
      end
      category_label
    end

    def get_jny_activity_category_label(category)
      case category
      when 'journey_request_status'
        I18n.t('js_translations.journeys.widgets.journey_activity_categories.journey_request_status')
      when 'status'
        I18n.t('js_translations.journeys.widgets.journey_activity_categories.activity_status')
      when 'journey_request_type'
        I18n.t('journeys.fields.type')
      when 'type'
        I18n.t('js_translations.journeys.widgets.journey_activity_categories.activity_type')
      when 'assignee_id'
        I18n.t('assigned_to')
      end
    end

    def trend_count_options(options = {})
      options.merge!({ trends: @trends })
      options.merge!({ dashboard_id: @dashboard.id }) if @dashboard
      options
    end

    def fetch_result
      return [] if @widgets.empty?
      fetch_count.each_with_object([]) do |(widget_id, count), result|
      result << {
          id: widget_id,
          widget_data: count
        }
    end
    end

    def preview_trend(options)
      [{ id: nil }]
    end

    def self.get_ticket_lookup_group_by(dropdown)
      "helpdesk_ticket_additional_data.#{dropdown.prefered_ff_col}"
    end

    def self.get_change_lookup_group_by(dropdown)
      "itil_change_additional_data.#{dropdown.prefered_ff_col}"
    end
  end
end
