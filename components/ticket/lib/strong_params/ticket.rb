# frozen_string_literal: true
module StrongParams
  module Ticket
    private

    def accessible_permit_keys
      "::Ticket::ApiTicketConstants::#{action_name.upcase}_FIELDS".constantize | [custom_field: custom_fields_permit_keys] | [:planned_start_date, :planned_end_date, :planned_effort,
                                                                                                                              :planned_start_date_date, :planned_start_date_time, :planned_end_date_date, :planned_end_date_time,
                                                                                                                              :ticket_type, :frDueBy, attachments: [:content, :resource, :description],
                                                                                                                              ticket_body_attributes: [:description_html, :description], cmdb_requests_attributes: [:item_ids]]
    end

    def default_fields_permit_keys
      [
        :subject, :description, :description_html, :email, :requester_id, :status, :urgency,
        :impact, :priority, :group_id, :responder_id, :department_id, :category, :sub_category,
        :item_category, :ticket_type, :planned_start_date, :planned_end_date, :planned_effort,
        :ticket_type, :due_by, :frDueBy, attachments: [:content, :resource, :description],
        ticket_body_attributes: [:description_html, :description], cmdb_requests_attributes: [:item_ids],
        custom_field: [custom_fields_permit_keys]
      ]
    end

    def custom_fields_permit_keys(module_path: nil, ember: false)
      module_path ||= nscname
      custom_fields.each_with_object([]) do |ticket_field, result|
        field_name = get_field_name(ticket_field, ember)
        if ticket_field.all_multi_select_field?
          ms_value = params.dig(*Array(module_path)).dig('custom_field', ticket_field.name)
          result << (ms_value.kind_of?(Array) ? { field_name => [] } : field_name)
          next
        end
        result << [field_name, "#{field_name}_date", "#{field_name}_time"] and next if ticket_field.field_type.eql?('custom_date')
        result << field_name
        ticket_field.nested_ticket_fields.each { |nf| result << get_field_name(nf, ember) } if ticket_field.nested_field?
      end
    end

    def get_field_name(ticket_field, ember)
      if ticket_field.field_type.to_sym.in?(%i(nested_field nested_child))
        ember ? ::Ticket::ApiTicketHelper.display_name(ticket_field.field_name) : ticket_field.field_name
      else
        ember ? ::Ticket::ApiTicketHelper.display_name(ticket_field.name) : ticket_field.name
      end
    end

    def emails_permit_key
      [:cc_emails, :bcc_emails, :to_emails].each_with_object([]) do |key, result|
        result.concat(params[nscname][key].kind_of?(Array) ? ["#{key}": []] : [key])
      end
    end

    def custom_fields
      Workspace.current_workspace(Workspace.current.try(:display_id)).ticket_fields_from_cache.reject { |f| f.default || f.field_type.eql?('custom_content') }
    end
  end
end
