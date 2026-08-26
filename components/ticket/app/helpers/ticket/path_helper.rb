# frozen_string_literal: true
module Ticket::PathHelper
  extend self

  def ticket_filter_view_path
    "#{ember_ticket_list_path}/view/"
  end

  def ticket_show_path(ticket_id = '')
    "#{ember_ticket_list_path}/#{ticket_id}"
  end

  def ticket_show_transition_hash(ticket_id, query_params = nil)
    route = Ember::Constants::ROUTES[:ticket_show]
    route[:models] = ticket_id
    route[:options] = { queryParams: query_params } if query_params
    route
  end

  def ember_ticket_list_path
    Ember::PathConstants::TICKETS_LIST_PATH
  end

  def ember_new_ticket_path
    Ember::PathConstants::NEW_TICKET_PATH
  end

  def ember_new_major_incident_ticket_path
    Ember::PathConstants::NEW_TICKET_MAJOR_INCIDENT_PATH
  end

  def ember_service_request_path
    Ember::PathConstants::CATALOG_REQUEST_ITEM_PATH
  end

  def ember_path(params)
    if params[:action].to_sym == :index
      ember_ticket_list_path
    elsif params[:action].to_sym == :new
      ember_new_ticket_path
    else
      "#{ember_ticket_list_path}/#{params[:id]}"
    end
  end

  def list_url_for(condition, value)
    safe_send("#{condition}_url", value)
  end

  def url_for_msp_dashboard(account, selector)
    "#{account.full_url}/a/tickets/view/#{selector}"
  end

  private

  def tags_url(value)
    "#{ember_ticket_list_path}/view/new_and_my_open?query_hash=[#{CGI.escape(query_hash('tags', [value.name]))}]"
  end

  def requester_url(value)
    "#{ember_ticket_list_path}/view/new_and_my_open?query_hash=[#{CGI.escape(query_hash('requester_id', [{'id': value.id, 'name': value.name}]))}]"
  end

  def reports_resolved_url(value)
    query_hash_for_status = query_hash('status', [::Ticket::ApiTicketConstants::RESOLVED, ::Ticket::ApiTicketConstants::CLOSED])
    query_hash_for_date_range = query_hash('created_at', get_date_range(value[:date_range]), 'is_greater_than')
    return "#{ember_ticket_list_path}/view/all_tickets?query_hash=[#{query_hash_for_status},#{query_hash_for_date_range}]" if value[:helptext_for].eql?('helpdesk')
    query_hash_for_reports = get_query_hash_for_reports(value)
    "#{ember_ticket_list_path}/view/all_tickets?query_hash=[#{query_hash_for_status},#{query_hash_for_date_range},#{query_hash_for_reports}]"
  end

  def reports_received_url(value)
    query_hash_for_date_range = query_hash('created_at', get_date_range(value[:date_range]), 'is_greater_than')
    return "#{ember_ticket_list_path}/view/all_tickets?query_hash=[#{query_hash_for_date_range}]" if value[:helptext_for].eql?('helpdesk')
    query_hash_for_reports = get_query_hash_for_reports(value)
    "#{ember_ticket_list_path}/view/all_tickets?query_hash=[#{query_hash_for_date_range},#{query_hash_for_reports}]"
  end

  def get_query_hash_for_reports(value)
    return query_hash('department_id', [value[:department]]) if value[:helptext_for].eql?('department')
    return query_hash('responder_id', [value[:agent]]) if value[:helptext_for].eql?('agent')
    query_hash('group_id', [value[:group]]) if value[:helptext_for].eql?('group')
  end

  def query_hash(condition, value, operator = 'is_in')
    {'value': value, 'condition': condition, 'operator': operator, 'type': 'default'}.to_json
  end

  def get_date_range(date_range)
    date_range = date_range.split(' - ')
    {'from': date_range[0], 'to': date_range[1]}
  end
end
