module Ticket::TicketsPrivateApiHelper

  def build_private_index_params(params={})
    stub_private_api
    params_hash = {
      filter: (params[:filter] || 'all_tickets'),
      include: (params[:include] || 'requester,ticket_states,ticket_status,responder,group,department,itil_ticket,multi_select_values'),
      order_by: (params[:order_by] || 'created_at'),
      order_type: (params[:order_type] || 'asc'),
      page: (params[:page] || '1'),
      version: '_'
    }
    params_hash[:query_hash] = params[:query_hash] if params[:query_hash]
    params_hash[:advanced_query_hash] = params[:advanced_query_hash] if params[:advanced_query_hash]
    params_hash[:fallback] = params[:fallback] if params[:fallback]
    params_hash[:only] = params[:only] if params[:only]
    params_hash[:requester_id] = params[:requester_id] if params[:requester_id]
    params_hash[:email] = params[:email] if params[:email]
    params_hash[:workspace_id] = params[:workspace_id] if params[:workspace_id]
    params_hash
  end

  def private_index_ticket_pattern(ticket, options={})
    response = private_api_ticket_pattern(ticket, options)
    if @account.urgency_impact_present?
      response[:urgency] = ticket.urgency
      response[:impact] = ticket.impact
    end
    response[:requester] = private_api_requester_pattern(ticket.requester) if options[:include].eql?('requester')
    response[:tags] = ticket.tag_names if options[:include].eql?('tags')
    response[:stats] = get_private_api_stats_pattern(ticket.ticket_states, options) if options[:include].eql?('stats')
    response[:department] = private_api_department_pattern(ticket&.department) if options[:include].eql?('department')
    response[:department_name] = ticket.department_name if options[:include].eql?('department')
    response[:responder] = private_api_responder_pattern(ticket&.responder) if options[:include].eql?('responder')
    response[:group] = private_api_group_pattern(ticket&.group) if options[:include].eql?('group')
    response[:requested_for_id] = ticket.requested_for if options[:include].eql?('itil_ticket')
    response[:state] = ticket.ticket_subject_style if options[:include].eql?('ticket_status')
    response
  end

  def get_private_api_stats_pattern(ticket_states, options)
    options[:kanban_board] ? private_api_board_stats_pattern(ticket_states) :  private_api_stats_pattern(ticket_states)
  end

  def private_api_board_stats_pattern(stats)
    {
      updated_at: stats.updated_at,
      status_updated_at: stats.status_updated_at,
      pending_since: stats.pending_since,
      resolved_at: stats.resolved_at,
      closed_at: stats.closed_at
    }
  end

  def private_api_ticket_pattern(ticket, options)
    custom_fields_hash = {}
    ticket.custom_field_via_cache(load_ms: options[:include].eql?('multi_select_values')).each { |k, v| custom_fields_hash[::Ticket::ApiTicketHelper.display_name(k)] = v.respond_to?(:utc) ? v.utc : ( (v.class == BigDecimal) ? v.to_s('F') : v ) }
    {
      cc_emails: (ticket.cc_email.present? ? ticket.cc_email[:cc_emails] : []),
      fwd_emails: (ticket.cc_email.present? ? ticket.cc_email[:fwd_emails] : []),
      reply_cc_emails: (ticket.cc_email.present? ? ticket.cc_email[:reply_cc] : []),
      id: ticket.display_id,
      fr_escalated: ticket.fr_escalated.to_s.to_bool,
      is_escalated: ticket.isescalated.to_s.to_bool,
      spam: ticket.spam.to_s.to_bool,
      email_config_id: ticket.email_config_id,
      group_id: ticket.group_id,
      priority: ticket.priority,
      requester_id: ticket.requester_id,
      responder_id: ticket.responder_id,
      source: ticket.source,
      status: ticket.status,
      subject: ticket.subject,
      department_id: ticket.department_id,
      type: ticket.ticket_type,
      custom_fields: custom_fields_hash,
      created_at: ticket.created_at.in_time_zone(@agent.time_zone),
      updated_at: ticket.updated_at.in_time_zone(@agent.time_zone),
      due_by: ticket.due_by.try(:utc),
      fr_due_by: ticket.frDueBy.try(:utc),
      category: ticket.category,
      sub_category: ticket.sub_category,
      item_category: ticket.item_category,
      deleted: ticket.deleted,
      human_display_id: ticket.human_display_id,
      display_id: ticket.display_id,
      closed_at: ticket.closed_at,
      status_page_ref_id: ticket.status_page_ref_id,
      workspace_id: ticket.workspace_id,
      tasks_dependency_type: ticket.tasks_dependency_type.to_i,
      is_editable: ticket.edit_privilege,
      email_failure: ticket.email_failure?,
      planned_start_date: ticket.planned_start_date,
      planned_end_date: ticket.planned_end_date,
      planned_effort: ticket.planned_effort
    }
  end

  def private_board_view_ticket_pattern(ticket, options = {})
    response = board_view_ticket_only_response(ticket)
    board_view_ticket_include_response(response, ticket, options)
    response
  end

  def board_view_ticket_only_response(ticket)
    response = {
      id: ticket.display_id,
      display_id: ticket.display_id,
      human_display_id: ticket.human_display_id,
      subject: ticket.subject,
      priority: ticket.priority,
      status: ticket.status,
      requester_id: ticket.requester_id,
      responder_id: ticket.responder_id,
      workspace_id: ticket.workspace_id,
      group_id: ticket.group_id,
      source: ticket.source,
      due_by: ticket.due_by.try(:utc),
      deleted: ticket.deleted,
      type: ticket.ticket_type
    }
    response[:email_failure] = ticket.email_failure?
    response
  end

  def board_view_ticket_include_response(response, ticket, options = {})
    response[:requester] = board_view_requester_pattern(ticket.requester) if options[:include].eql?('requester')
    response[:responder] = private_api_responder_pattern(ticket&.responder) if options[:include].eql?('responder')
    response[:group] = private_api_group_pattern(ticket&.group) if options[:include].eql?('group')
    response[:stats] = get_private_api_stats_pattern(ticket.ticket_states, { kanban_board: true }) if options[:include].eql?('stats')
    response[:state] = ticket.ticket_subject_style if options[:include].eql?('ticket_status')
  end

  def board_view_requester_pattern(requester)
    # excluding these here as we are excluding in the actual blueprint mentioned below
    # app/blueprints/user_blueprint.rb#requester_ticket_board
    private_api_requester_pattern(requester).except(:location_id)
  end

  def private_api_requester_pattern(requester)
    requester_pattern_hash = {
      deleted: requester.deleted,
      email: requester.email,
      id: requester.id,
      mobile: requester.mobile,
      name: requester.name,
      phone: requester.phone,
      job_title: requester.job_title,
      location_name: requester.location_name,
      avatar_url: requester.avatar_url,
      forgotten: requester.forgot?,
      helpdesk_agent: requester.helpdesk_agent,
      vip_user: requester.vip_user,
      location_id: requester.location_id
    }
    requester_pattern_hash
  end

  def private_api_stats_pattern(stats)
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

  def private_api_department_pattern(dept)
    return {} if dept.nil?
    {
      id: dept.id,
      name: dept.name
    }
  end

  def private_api_responder_pattern(responder)
    return {} if responder.nil?
    {
      deleted: responder.deleted,
      email: responder.email,
      id: responder.id,
      mobile: responder.mobile,
      name: responder.name,
      phone: responder.phone,
      status_page_ref_id: responder.status_page_ref_id || nil,
      forgotten: responder.forgot?
    }
  end

  def private_api_group_pattern(group)
    return {} if group.nil?
    {
      id: group.id,
      name: group.name
    }
  end
end
