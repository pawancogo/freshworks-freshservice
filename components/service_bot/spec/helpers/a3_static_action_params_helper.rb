# frozen_string_literal: true

module A3StaticActionParamsHelper
  def static_action_base_params(
    message_source_type: 'SHOW_MY_TICKETS',
    action_annotations: [],
    message_content: 'Here are your tickets'
  )
    {
      product_ticket_id: 'conv-123',
      product_user_id: 'user-1',
      intent_params: {
        messages: [
          {
            type: 'text',
            message_source_type: message_source_type,
            message_content: { content: message_content },
            action_annotations: action_annotations
          }
        ]
      },
      metadata: {
        channel_context: {
          channel_type: 'support_portal',
          event_type: 'message_received',
          rts_channel: 'rts-channel-456',
          request_id: 'req-456'
        }
      }
    }.with_indifferent_access
  end

  def sample_ticket_data(overrides = {})
    {
      id: 101,
      human_display_id: '#SR-101',
      subject: 'VPN not working',
      created_at: '2026-03-20',
      due_by: '2026-03-20',
      ticket_type: 'Incident',
      url: '/tickets/101',
      icon_url: '/icons/incident.png',
      status: { id: 2, name: 'Open' },
      priority: { id: 1, name: 'Low' },
      responder: { name: 'Agent Smith' }
    }.merge(overrides)
  end

  def sample_approval_data(overrides = {})
    {
      id: 501,
      approvable_type: 'Helpdesk::Ticket',
      public_url: '/approvals/501',
      approval_status: 'requested',
      created_at: '2026-03-19',
      approvable: {
        id: 101,
        subject: 'VPN not working',
        human_display_id: '#SR-101',
        type: 'Helpdesk::Ticket'
      }
    }.merge(overrides)
  end

  def system_action_annotation_with_tickets(tickets, request_status: 'open')
    {
      meta: { system_action_info: { id: 'action-1' } },
      request: { body: { status: request_status } },
      response: { body: tickets }
    }
  end

  def params_with_tickets(tickets, request_status: 'open', extra_annotations: [])
    response_body = { output: { result: { tickets: Array.wrap(tickets) } } }
    annotation = system_action_annotation_with_tickets(response_body, request_status: request_status)
    static_action_base_params(action_annotations: [annotation] + extra_annotations)
  end

  def params_with_specific_ticket_hash(ticket, request_status: 'open', extra_annotations: [])
    response_body = { output: { result: { ticket: ticket } } }
    annotation = system_action_annotation_with_tickets(response_body, request_status: request_status)
    static_action_base_params(action_annotations: [annotation] + extra_annotations)
  end

  def params_with_tickets_json_string(tickets, request_status: 'open', extra_annotations: [])
    response_body = { output: { result: { tickets: Array.wrap(tickets) } } }.to_json
    annotation = system_action_annotation_with_tickets(response_body, request_status: request_status)
    static_action_base_params(action_annotations: [annotation] + extra_annotations)
  end

  def params_without_tickets(request_status: 'open')
    annotation = system_action_annotation_with_tickets([], request_status: request_status)
    static_action_base_params(action_annotations: [annotation])
  end

  def params_with_request_body_string(tickets, request_status: 'open', extra_annotations: [])
    annotation = system_action_annotation_with_tickets(tickets, request_status: request_status)
    annotation[:request][:body] = { status: request_status }.to_json
    static_action_base_params(action_annotations: [annotation] + extra_annotations)
  end

  def params_with_approvals(approvals, extra_annotations: [])
    response_body = { output: { result: { approvals: approvals } } }
    annotation = system_action_annotation_with_tickets(response_body)
    static_action_base_params(message_source_type: 'SHOW_MY_APPROVALS', action_annotations: [annotation] + extra_annotations)
  end

  def params_with_approvals_json_string(approvals, extra_annotations: [])
    response_body = { output: { result: { approvals: Array.wrap(approvals) } } }.to_json
    annotation = system_action_annotation_with_tickets(response_body)
    static_action_base_params(message_source_type: 'SHOW_MY_APPROVALS', action_annotations: [annotation] + extra_annotations)
  end

  def params_without_approvals
    response_body = { output: { result: { approvals: [] } } }
    annotation = system_action_annotation_with_tickets(response_body)
    static_action_base_params(message_source_type: 'SHOW_MY_APPROVALS', action_annotations: [annotation])
  end

  # MS Teams A3: `system_action_info.id` must be `show_my_approvals` for annotation-driven list handlers.
  def msteams_a3_show_my_approvals_params(approval_rows, extra_annotations: [])
    body = { output: { result: { approvals: Array.wrap(approval_rows) } } }
    annotation = {
      meta: { system_action_info: { id: 'show_my_approvals' } },
      request: { body: '{}' },
      response: { body: body }
    }
    static_action_base_params(message_source_type: 'SHOW_MY_APPROVALS', action_annotations: [annotation] + extra_annotations)
  end

  def msteams_a3_show_my_approvals_params_json_string(approval_rows, extra_annotations: [])
    body = { output: { result: { approvals: Array.wrap(approval_rows) } } }.to_json
    annotation = {
      meta: { system_action_info: { id: 'show_my_approvals' } },
      request: { body: '{}' },
      response: { body: body }
    }
    static_action_base_params(message_source_type: 'SHOW_MY_APPROVALS', action_annotations: [annotation] + extra_annotations)
  end

  def params_with_no_annotations
    static_action_base_params(action_annotations: [])
  end

  def params_with_nil_annotations
    params = static_action_base_params
    params[:intent_params][:messages].first.delete(:action_annotations)
    params
  end
end
