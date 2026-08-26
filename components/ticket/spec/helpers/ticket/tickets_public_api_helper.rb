module Ticket::TicketsPublicApiHelper

  def build_index_params(params={})
    stub_public_api
    params_hash = {
      order_by: (params[:order_by] || 'created_at'),
      order_type: (params[:order_type] || 'asc'),
      page: (params[:page] || '1')
    }
    params_hash[:include] = params[:include] if params[:include]
    params_hash[:filter] = params[:filter] if params[:filter]
    params_hash[:requester_id] = params[:requester_id] if params[:requester_id]
    params_hash[:email] = params[:email] if params[:email]
    params_hash[:type] = params[:type] if params[:type]
    params_hash
  end

  def ticket_pattern(ticket, options={})
    response = public_api_ticket_pattern(ticket)
    response[:requester] = requester_pattern(ticket.requester) if options[:include].eql?('requester')
    response[:tags] = ticket.tag_names if options[:include].eql?('tags')
    response[:stats] = stats_pattern(ticket.ticket_states) if options[:include].eql?('stats')
    response[:workspace_id] = options[:workspace_id] if options[:workspace_id]
    response
  end

  def public_api_ticket_pattern(ticket)
    custom_fields_hash = {}
    ticket.custom_field_via_cache.each { |k, v| custom_fields_hash[::Ticket::ApiTicketHelper.display_name(k)] = v.respond_to?(:utc) ? v.utc : ( (v.class == BigDecimal) ? v.to_s('F') : v ) }
    {
      cc_emails: (ticket.cc_email.present? ? ticket.cc_email[:cc_emails] : []),
      fwd_emails: (ticket.cc_email.present? ? ticket.cc_email[:fwd_emails] : []),
      reply_cc_emails: (ticket.cc_email.present? ? ticket.cc_email[:reply_cc] : []),
      description: ticket.description_html,
      description_text: ticket.description,
      id: ticket.display_id,
      fr_escalated: ticket.fr_escalated.to_s.to_bool,
      is_escalated: ticket.isescalated.to_s.to_bool,
      spam: ticket.spam.to_s.to_bool,
      email_config_id: ticket.email_config_id,
      group_id: ticket.group_id,
      priority: ticket.priority,
      requester_id: ticket.requester_id,
      requested_for_id: ticket.requested_for,
      responder_id: ticket.responder_id,
      source: ticket.source,
      status: ticket.status,
      subject: ticket.subject,
      department_id: ticket.department_id,
      type: ticket.ticket_type,
      to_emails: ticket.to_emails,
      custom_fields: custom_fields_hash,
      created_at: ticket.created_at.in_time_zone(@agent.time_zone),
      updated_at: ticket.updated_at.in_time_zone(@agent.time_zone),
      due_by: ticket.due_by.try(:utc),
      fr_due_by: ticket.frDueBy.try(:utc),
      category: ticket.category,
      sub_category: ticket.sub_category,
      item_category: ticket.item_category,
      deleted: ticket.deleted,
      tasks_dependency_type: ticket.tasks_dependency_type || Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
    }
  end

  def requester_pattern(requester)
    {
      email: requester.email,
      id: requester.id,
      mobile: requester.mobile,
      name: requester.name,
      phone: requester.phone
    }
  end

  def stats_pattern(stats)
    {
      created_at: stats.created_at,
      updated_at: stats.updated_at,
      ticket_id: stats.ticket_id,
      opened_at: stats.opened_at,
      group_escalated: stats.group_escalated,
      inbound_count: stats.inbound_count,
      status_updated_at: stats.status_updated_at,
      outbound_count: stats.outbound_count,
      pending_since: stats.pending_since,
      resolved_at: stats.resolved_at,
      closed_at: stats.closed_at,
      first_assigned_at: stats.first_assigned_at,
      assigned_at: stats.assigned_at,
      agent_responded_at: stats.agent_responded_at,
      first_responded_at: stats.first_response_time,
      first_resp_time_in_secs: stats.first_resp_time_by_bhrs,
      resolution_time_in_secs: stats.resolution_time_by_bhrs,
      requester_responded_at: stats.requester_responded_at
    }
  end
end
