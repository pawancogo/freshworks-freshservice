# frozen_string_literal: true
module UpdateApprovalCardHelper
  def expected_values(ticket, requester, approval, url)
    {
        account_domain: "https://#{Account.current.full_domain}",
        approval: {
          approval_id: approval.id,
          human_display_id: ticket.human_display_id,
          subject: ticket.subject,
          type: "Helpdesk::Ticket",
          status: ticket.status_name,
          description: ticket.description.truncate(200),
          priority: ticket.priority_name,
          approval_requested_by: approval.user.name,
          approval_requested_by_first_name: approval.user&.first_name(strip: true),
          requested_for: requester.name,
          requested_items: [
              {
                  name: "Design Software Kit",
                  quantity: "--",
                  price: "--",
                  icon_name: url
              }
          ],
          requested_items_count: 1,
          total_cost: "$ 0.00",
          impact: nil,
          start: nil,
          end: nil,
          change_requester: nil,
          approval_status: :requested,
          jwt_token: approval.generate_jwt_token(true),
          display_id: ticket.display_id,
          public_url: "https://localhost.freshgenie.com/public/approvals/token?value=dummy",
          created_at: approval.created_at.try(:utc),
          assigned_to: approval.member&.name&.strip,
          custom_fields_title: {
              ms_teams: "📋 Other details (0)",
              slack: ":clipboard: Other details (0)"
          },
          default_fields: [
              {
                  msteams_label: "🕹 Status",
                  slack_label: ":joystick: Status",
                  value: ticket.status_name
              },
              {
                  msteams_label: "⏳ Priority",
                  slack_label: ":hourglass_flowing_sand: Priority",
                  value: ticket.priority_name
              },
              {
                  msteams_label: "💰 Total Cost",
                  slack_label: ":moneybag: Total Cost",
                  value: "$ 0.00"
              },
              {
                  msteams_label: "👤 Approval Requested By",
                  slack_label: ":bust_in_silhouette: Approval Requested By",
                  value: {
                      name: approval.user.name,
                      user_handles: approval.user.name
                  }
              },
              {
                  msteams_label: "👥 Request for",
                  slack_label: ":busts_in_silhouette: Request for",
                  value: {
                      name: requester.name,
                      user_handles: requester.name
                  }
              },
              {
                  msteams_label: "👨‍🔧 Agent",
                  slack_label: ":male-mechanic: Agent",
                  value: {
                      name: ticket.responder.name,
                      user_handles: ticket.responder.name
                  }
              }
          ],
          custom_fields: [],
          attachments: []
      },
      meta: {
          reply_note: true,
          private_note: true
      },
      translations: {
          priority: "Priority",
          status: "Status",
          approval_requested_by: "Approval Requested By",
          impact: "Impact",
          planned_start_date: "Planned Start Date",
          planned_end_date: "Planned End Date",
          change_requester: "Change Requester",
          request_for: "Request for",
          total_cost: "Total Cost",
          requested_item: "Requested Item",
          qty: "Qty",
          price: "Price",
          approve: "Approve",
          reject: "Reject",
          more_details: "More Details",
          submit: "Submit",
          approve_comment: "Add approval comment",
          reject_comment: "Add reject comment (mandatory)",
          view_all_approvals: "View all approvals",
          approval_action_success: "You have **requested** the request **[##{ticket.human_display_id}]** ",
          approval_completed: "Approval for **[##{ticket.human_display_id}]** was **requested** already",
          add_a_comment: "Add a reply (mandatory)",
          reply: "Reply",
          private_note_comment: "Add a private note (mandatory)",
          add_private_note: "Add Private Note"
      }
    }
  end
end
