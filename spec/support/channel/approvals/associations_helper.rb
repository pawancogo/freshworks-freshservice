# frozen_string_literal: true

module Channel
  module Approvals
    module AssociationsHelper
      def tickets_final_response(tickets:)
        {
          "tickets": tickets.map { |ticket| ticket_base_response(ticket) }
        }
      end

      def ticket_base_response(ticket)
        {}.tap do |ticket_resp|
          ticket_resp[:is_escalated] = ticket.isescalated
          ticket_resp[:_model] = 'ticket'
          ticket_resp[:approval_status] = ticket.approval_status_value
          ticket_resp[:base_url] = "#{Account.current.url_protocol}://#{ticket.portal_host}"
          ticket_base_attributes(ticket_resp, ticket)
          ticket_date_attributes(ticket_resp, ticket)
          ticket_hash_response_attributes(ticket_resp, ticket)
          ticket_category_attributes(ticket_resp, ticket)
          ticket_email_attributes(ticket_resp, ticket)
          ticket_integer_attributes(ticket_resp, ticket)
        end
      end

      def ticket_base_attributes(ticket_resp, ticket)
        attributes = [:subject, :fr_escalated, :deleted, :spam, :ticket_type, :human_display_id, :requester_location_name]
        attributes.each { |attrib| ticket_resp[attrib] = ticket.send(attrib) }
      end

      def ticket_date_attributes(ticket_resp, ticket)
        ticket_resp[:created_at] = ticket.created_at
        ticket_resp[:updated_at] = ticket.updated_at
        ticket_resp[:due_by] = ticket.due_by
        ticket_resp[:fr_due_by] = ticket.frDueBy
      end

      def ticket_hash_response_attributes(ticket_resp, ticket)
        ticket_resp[:requester] = ticket.requester.blueprint.render_as_hash(ticket.requester, view: :basic)
        ticket_resp[:status] = ticket.status_hash
        ticket_resp[:source] = ticket.source_hash
        ticket_resp[:priority] = ticket.priority_hash
        ticket_resp[:urgency] = ticket.urgency_hash
        ticket_resp[:impact] = ticket.impact_hash
        ticket_resp[:sla_in_business_hour] = BusinessCalendar.sla_in_business_hours?(ticket)
        ticket_resp[:workspace_type] = ticket.workspace.category_name
      end

      def ticket_email_attributes(ticket_resp, ticket)
        ticket_resp[:email_config_id] = ticket.email_config_id
        ticket_resp[:fwd_emails] = ticket.get_cc_emails(:fwd_emails)
        ticket_resp[:reply_cc_emails] = ticket.get_cc_emails(:reply_cc)
        ticket_resp[:cc_emails] = ticket.get_cc_emails(:cc_emails)
        ticket_resp[:to_email] = ticket.to_email
      end

      def ticket_category_attributes(ticket_resp, ticket)
        attributes = [:category, :sub_category, :item_category]
        attributes.each { |attrib| ticket_resp[attrib] = ticket.send(attrib) }
      end

      def ticket_integer_attributes(ticket_resp, ticket)
        attributes = [:group_id, :department_id, :responder_id, :id, :display_id, :workspace_id, :business_calendar_id]
        attributes.each { |attrib| ticket_resp[attrib] = ticket.send(attrib) }
      end

      def itil_changes_final_response(itil_changes:)
        {
          "itil_changes": itil_changes.map { |itil_change| itil_change_base_response(itil_change) }
        }
      end

      def itil_change_base_response(itil_change)
        {}.tap do |itil_change_resp|
          itil_change_resp[:subject] = itil_change.subject
          itil_change_resp[:deleted] = itil_change.deleted
          itil_change_resp[:human_display_id] = itil_change.human_display_id
          itil_change_resp[:_model] = 'change'
          itil_change_resp[:base_url] = "#{Account.current.url_protocol}://#{itil_change.portal_host}"
          itil_change_date_attributes(itil_change_resp, itil_change)
          itil_change_hash_response_attributes(itil_change_resp, itil_change)
          itil_change_category_attributes(itil_change_resp, itil_change)
          itil_change_count_attributes(itil_change_resp, itil_change)
          itil_change_integer_attributes(itil_change_resp, itil_change)
        end
      end

      def itil_change_date_attributes(itil_change_resp, itil_change)
        itil_change_resp[:created_at] = itil_change.created_at
        itil_change_resp[:updated_at] = itil_change.updated_at
        itil_change_resp[:planned_start_date] = itil_change.planned_start_date
        itil_change_resp[:planned_end_date] = itil_change.planned_end_date
      end

      def itil_change_hash_response_attributes(itil_change_resp, itil_change)
        itil_change_resp[:requester] = itil_change.requester.blueprint.render_as_hash(itil_change.requester, view: :basic)
        itil_change_resp[:status] = itil_change.status_hash
        itil_change_resp[:priority] = itil_change.priority_hash
        itil_change_resp[:impact] = itil_change.impact_hash
        itil_change_resp[:risk] = itil_change.risk_hash
        itil_change_resp[:change_type] = itil_change.change_type_hash
        itil_change_resp[:approval_status] = { id: itil_change.approval_status, name: Itil::Approval.translate_status_by_key(itil_change.approval_status) }
      end

      def itil_change_count_attributes(itil_change_resp, itil_change)
        itil_change_resp[:associated_problem_count] = itil_change.list_problems.visible.count
        itil_change_resp[:associated_incident_count] = itil_change.list_incidents.visible.count
        itil_change_resp[:associated_change_caused_count] = itil_change.list_incidents_caused.visible.count
        itil_change_resp[:associated_ci_count] = itil_change.associated_assets.count
      end

      def itil_change_category_attributes(itil_change_resp, itil_change)
        attributes = [:category, :sub_category, :item_category]
        attributes.each { |attrib| itil_change_resp[attrib] = itil_change.send(attrib) }
      end

      def itil_change_integer_attributes(itil_change_resp, itil_change)
        attributes = [:group_id, :owner_id, :release_id, :project_id, :import_id, :department_id, :id, :display_id, :workspace_id]
        attributes.each { |attrib| itil_change_resp[attrib] = itil_change.send(attrib) }
      end

      def users_final_response(users:)
        {
          "users": users.map { |user| user_base_response(user) }
        }
      end

      def user_base_response(user)
        {}.tap do |user_resp|
          attributes = [:active, :address, :created_at, :deleted, :deleted_at, :email,
                        :helpdesk_agent, :id, :import_id, :job_title, :language, :location_id,
                        :mobile, :name, :phone, :time_format, :time_zone, :updated_at, :user_role, :vip_user, :whitelisted, :api_key_enabled]
          attributes.each { |attrib| user_resp[attrib] = user.send(attrib) }
        end
      end
    end
  end
end
