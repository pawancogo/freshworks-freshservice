module Ticket::TicketModelExtension

   def self.csv_headers
      default_fields_custom_label = Helpdesk::TicketField.customised_labels_for_default_fields
      results = [
         {label: I18n.t("export_data.fields.ticket_id"), value: "display_id", selected: true},
         {label: I18n.t("export_data.fields.subject"),   value: "subject", alias: "ticket_subject".freeze, selected: true},
         {label: I18n.t("export_data.fields.description"), value: "description", selected: false},
         {label: default_fields_custom_label[:status], value: "status_name", alias: "status".freeze, selected: true},
         {label: default_fields_custom_label[:priority], value: "priority_name", alias: "priority".freeze, selected: false},
         {label: default_fields_custom_label[:source], value: "source_name", alias: "source".freeze, selected: false},
         {label: I18n.t("export_data.fields.type"), value: "ticket_type", selected: false},
         {label: I18n.t(msp_content("user.department")), value: "department_name", selected: false},
         {label: I18n.t("export_data.fields.requester_name"), value: "requester_name", alias: "requester".freeze, selected: false},
         {label: I18n.t("export_data.fields.requester_email"), value: "requester_info", selected: true},
         {label: I18n.t("export_data.fields.agent"), value: "responder_name", alias: "responder_id".freeze, selected: false},
         {label: I18n.t("export_data.fields.group"), value: "group_name", selected: false},
         {label: I18n.t("export_data.fields.created_time"), value: "created_at", alias: "created_at_date".freeze, selected: false},
         {label: I18n.t("export_data.fields.due_by_time"), value: "due_by", alias: "due_date".freeze, selected: false},
         {label: I18n.t("export_data.fields.resolved_time"), value: "resolved_at", selected: false},
         {label: I18n.t("export_data.fields.closed_time"), value: "closed_at", alias: "closed_at_date".freeze, selected: false},
         {label: I18n.t("export_data.fields.updated_time"), value: "updated_at", alias: "updated_at_date".freeze, selected: false},
         {label: I18n.t("export_data.fields.initial_response_time"), value: "first_response_time", selected: false},
         {label: I18n.t("export_data.fields.time_tracked"), value: "time_tracked_hours", selected: false},
         {label: I18n.t("export_data.fields.fr_time"), value: "first_res_time_bhrs", selected: false},
         {label: I18n.t("export_data.fields.resolution_time"), value: "resolution_time_bhrs", selected: false},
         {label: I18n.t("export_data.fields.agent_interactions"), value: "outbound_count", selected: false},
         {label: I18n.t("export_data.fields.customer_interactions"), value: "inbound_count", selected: false},
         {label: I18n.t("export_data.fields.resolution_status"), value: "resolution_status", selected: false},
         {label: I18n.t("export_data.fields.first_response_status"), value: "first_response_status", selected: false},
         {label: I18n.t("export_data.fields.tags"), value: "ticket_tags", selected: false},
         {label: I18n.t("export_data.fields.survey_result"), value: "ticket_survey_results", selected: false}
      ]
      if Account.current.urgency_impact_present?
         index = results.index { |i| i[:value] == "priority_name" }
         results.insert(index + 1, {label: default_fields_custom_label[:urgency], value: "urgency_name", alias: "urgency".freeze, selected: false})
         results.insert(index + 2, {label: default_fields_custom_label[:impact], value: "impact_name", alias: "impact".freeze, selected: false})
      end
      if Account.current.features_included?(:default_category)
         results << {label: I18n.t("ticket_fields.fields.category"), value: "category", type: "nested_field",  selected: false, levels: Account.current.ticket_fields.category_field.nested_levels}
      end
      if Account.current.workload_management_enabled?
        results << {label: I18n.t('export_data.fields.planned_start_date'), value: 'planned_start_date', selected: false}
        results << {label: I18n.t('export_data.fields.planned_end_date'), value: 'planned_end_date', selected: false}
        results << {label: I18n.t('export_data.fields.planned_effort'), value: 'planned_effort', selected: false}
      end
      results << { label: I18n.t('export_data.fields.association_type'), value: 'association_type', selected: false }
      results << { label: I18n.t('export_data.fields.requester_vip'), value: 'requester_vip', selected: false }
      results << { label: I18n.t('export_data.fields.requester_location'), value: 'requester_location_name', selected: false }
      results << { label: I18n.t('export_data.fields.resolution_notes'), value: 'resolution_notes_data', selected: false }
      results << {label: I18n.t("custom_reports.ticket.filter.approval_status"), value: "approval_status_name", alias: 'approval_status'.freeze, selected: false}
      results << {label: I18n.t("problem_fields.fields.workspace"), value: "workspace_name", alias: "workspace", selected: true}
      results << {label: I18n.t('search.created_by'), value: 'created_by_name', alias: "created_by".freeze, selected: true} if Account.current.created_by_field?
      results << {label: ::I18n.t('export_data.fields.skill'), value: 'skill_name', selected: false} if ::Account.current.agent_skills_configured?
      workspace_state_field = WorkspaceStrategies::Helpers::Ticket.fetch('workspace_state_field')
      results << workspace_state_field  if workspace_state_field
      results
   end

   def self.field_name(value)
      FIELD_NAME_MAPPING[value].blank? ? value : FIELD_NAME_MAPPING[value]
   end

   def self.msp_content(content)
      Account.current.features_included?(:msp_plugin) ? content.concat('_msp') : content
  end

   FIELD_NAME_MAPPING = {
      "status_name" => "status",
      "priority_name" => "priority",
      "source_name" => "source",
      "requester_info" => "requester",
      "responder_name" => "agent",
      "group_name" => "group",
      "urgency_name" => "urgency", 
      "impact_name" => "impact"
   }
end
