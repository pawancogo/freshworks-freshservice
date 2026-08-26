# frozen_string_literal: true
module StrongParams
  module Change
    include StrongParams::Itil

    private

    def itil_change_permit_keys
      default_fields_permit_keys | itil_body_permit_keys | itil_change_planning_permit_keys |
      [custom_field_attributes: custom_fields_permit_keys] | cmdb_config_item_permit_keys
    end

    def itil_change_planning_permit_keys
      permit_keys = {
        change_reason_attributes: itil_chn_planning_permit_keys,
        change_impact_attributes: itil_chn_planning_permit_keys,
        change_plan_attributes: itil_chn_planning_permit_keys,
        backout_plan_attributes: itil_chn_planning_permit_keys
      }

      permit_keys.merge!(
        Account.current.itam_powered_from_device42? ?
          { device42_cmdb_requests_attributes: device42_cmdb_requests_attributes_permit_keys } :
          { cmdb_requests_attributes: cmdb_requests_attributes_permit_keys }
      )

      [permit_keys] | itil_change_planning_custom_fields
    end

    def itil_change_planning_custom_fields
      change_planning_fields = Account.current.change_analysis_fields_from_cache.select { |field| !field.is_default_field? }
      result = change_planning_fields.each_with_object([]) do |planning_field, result|
        result << { "#{planning_field.name}": itil_chn_planning_permit_keys }
      end
      result.present? ? [change_analysis_plans_attributes: result] : []
    end

    def custom_fields
      current_account.change_fields_from_cache(true).reject { |rf| rf.is_default_field? }
    end

    def itil_chn_planning_permit_keys
      [:description, :description_html, attachments_attributes: [:content, :resource, :description]]
    end

    def cmdb_requests_attributes_permit_keys
      item_ids = super
      action_name.eql?('attach_ci') ? item_ids | [:type] : item_ids
    end

    def device42_cmdb_requests_attributes_permit_keys
      ::Itam::Constants::ALLOWED_ITAM_QUERY_FIELD_NAMES
    end

    def cmdb_config_item_permit_keys
      return [:config_item_ids] unless params[permit_cname].dig(:config_item_ids)&.kind_of?(Array)
      [config_item_ids: []]
    end

    def custom_fields_permit_keys
      return {} if params[permit_cname].dig(:custom_field_attributes).blank?
      super
    end

    def default_fields_permit_keys
      [
        :email, :requester_id, :subject, :change_type, :status, :impact, :priority, :risk, :group_id, :owner_id,
        :planned_start_date, :planned_start_date_date, :planned_start_date_time, :planned_end_date_date,
        :planned_end_date_time, :planned_end_date, :planned_effort, :department_id, :category, :created_at,
        :sub_category, :item_category, :change_window_id, :state_flow_id, :workspace_id, :description, :description_html,
        [attachments: [:content, :resource, :description]]
      ]
    end

    def parent_module_name
      :change
    end
  end
end
