# frozen_string_literal: true
module Admin
  module Constants
    module SupervisorRuleConstants
      TICKET_FIELDS = [
        # [name             value              operator_type  dom_type]
        %w[subject          ticket.subject     text           text],
        %w[priority         ticket.priority    choicelist     dropdown],
        %w[ticket_type      ticket.type        choicelist     dropdown],
        %w[status           ticket.status      choicelist     dropdown],
        %w[category         ticket.category    nestedlist     nested_field],
        %w[source           ticket.source      choicelist     dropdown],
        %w[responder_id     ticket.agent       object_id      dropdown],
        %w[group_id         ticket.group       object_id      dropdown],
        %w[department_name  department_name    text           text]
      ]

      WORKSPACE_FIELD = [
        %w[workspace_id   clients.client  dropdown  autocompelete_select]
      ]

      CONTACT_FIELDS = [
        %w[contact_name         contact_name                                    text       text],
        %w[user_job_title       admin.supervisor_rule.contact_fields.title      text       text],
        %w[time_zone            admin.supervisor_rule.contact_fields.time_zone  dropdown   dropdown],
        %w[language             admin.supervisor_rule.contact_fields.language   dropdown   dropdown],
        %w[vip_user             admin.supervisor_rule.contact_fields.vip_user   checkbox   checkbox],
        %w[location             admin.supervisor_rule.contact_fields.location   dropdown   autocompelete_select]
      ]

      LINE_SEPARATOR = '-----------------------'

      REQUESTER_NAME_FIELD = [
        [-1, LINE_SEPARATOR],
        # [name         value         operator_type   dom_type  evaluate_on]
        %w[contact_name contact_name  text            text      requester]
      ]

      EMAIL_BASED_FIELDS = [
        [-1, LINE_SEPARATOR],
        %w[from_email from_email email  autocompelete],
        %w[to_emails  to_email   email  text]
      ]

      TIME_BASED_FIELDS = [
        [-1, LINE_SEPARATOR],
        %w[created_at             ticket.created_at                 hours  number],
        %w[pending_since          ticket.pending_since              hours  number],
        %w[resolved_at            ticket.resolved_at_supervisor     hours  number],
        %w[closed_at              ticket.closed_at_supervisor       hours  number],
        %w[opened_at              ticket.opened_at                  hours  number],
        %w[first_assigned_at      ticket.first_assigned_at          hours  number],
        %w[assigned_at            ticket.assigned_at                hours  number],
        %w[requester_responded_at ticket.requester_responded_at     hours  number],
        %w[agent_responded_at     ticket.agent_responded_at         hours  number],
        %w[frDueBy                ticket.first_response_due         hours  number],
        %w[due_by                 ticket.due_by                     hours  number]
      ]

      INTERACTION_BASED_FIELDS = [
        [-1, LINE_SEPARATOR],
        %w[inbound_count  ticket.inbound_count  hours number],
        %w[outbound_count ticket.outbound_count hours number]
      ]

      UNSUPPORTED_FIELD_TYPES = %w[custom_text custom_paragraph custom_date custom_phone_number custom_url]
    end
  end
end
