# frozen_string_literal: true
module UpdateTicketCardHelper
  def si_output_payload(ticket)
    {
      "account_domain": "https://localhost.freshgenie.com",
      "ticket": {
        "display_id": ticket.display_id,
        "human_display_id": "SR-#{ticket.display_id}",
        "subject": ticket.subject,
        "due_by": ticket.due_by,
        "ticket_type": "Service Request",
        "status": "Open",
        "priority": "Low",
        "description_text_truncated": ticket.description,
        "show_requested_items": false,
        "icon_url": nil,
        "total_cost": "$0.00",
        "requested_items_count": 0,
        "requested_items": [],
        "workspace_name": ticket.workspace_name,
        "workspace_id": ticket.workspace_id
      },
      "translations": {
        "status": "Status",
        "priority": "Priority",
        "due_by": "Due by",
        "reply": "Reply",
        "submit": "Submit",
        "add_a_comment": "Add a reply (mandatory)",
        "add_private_note": "Add Private Note",
        "more_details": "More Details",
        "private_note_comment": "Add a private note (mandatory)",
        "total_cost": "Total Cost",
        "requested_item": "Requested Item",
        "qty": "Qty",
        "price": "Price"
      },
      "meta": {
        "agent": true,
        "show_reply": true
      }
    }
  end

  def incident_output(ticket)
    {
      "account_domain": "https://localhost.freshgenie.com",
      "ticket": {
        "display_id": ticket.display_id,
        "human_display_id": "INC-#{ticket.display_id}",
        "subject": ticket.subject,
        "due_by": ticket.due_by,
        "ticket_type": "Incident",
        "status": "Open",
        "priority": "Low",
        "description_text_truncated": ticket.description,
        "show_requested_items": false,
        "icon_url": nil,
        "workspace_name": ticket.workspace_name,
        "workspace_id": ticket.workspace_id
      },
      "translations": {
        "status": "Status",
        "priority": "Priority",
        "due_by": "Due by",
        "reply": "Reply",
        "submit": "Submit",
        "add_a_comment": "Add a reply (mandatory)",
        "add_private_note": "Add Private Note",
        "more_details": "More Details",
        "private_note_comment": "Add a private note (mandatory)"
      },
      "meta": {
        "agent": true,
        "show_reply": true
      }
    }
  end
end
