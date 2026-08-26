# frozen_string_literal: true
class Itil::Integrations::Pagerdutyv3Handler < Struct.new(:msg, :current_account, :installed_app_data)
  include Itil::Integrations::PagerdutyUtil::HandlerMethods
  include Itil::Integrations::PagerdutyApi
  include Itil::RedisKeys
  include Redis::AlertRedis

  EVENT_LIST = [ 'incident.triggered', 'incident.annotated', 'incident.acknowledged', 'incident.unacknowledged', 'incident.resolved', 'incident.escalated', 'incident.delegated']

  def notify
    begin
      send( msg["event"]["event_type"].split(".")[1], msg) if msg["event"]["data"] && EVENT_LIST.include?(msg["event"]["event_type"])
    rescue => e
      Rails.logger.error "Error  :::::::::::::: #{e}"
      NewRelic::Agent.notice_error(e, {account_id: current_account.id})
    end
  end

  private

  def load_pd_and_fs_tickets(msg)
    set_response_values(msg)
    @pd_ticket = msg["event"]["data"]
    @ticket_id = @integrated_resource_object.local_integratable_id if @integrated_resource_object
  end

  def set_response_values(msg)
    @remote_id = msg['event']['data']['id']
    @flag_key =  @remote_id && Redis::RedisKeys.multi_key(:pagerduty_sync, current_account.id, @remote_id)
    @flag_key_value = @flag_key && get_others_redis_key(@flag_key)
    @integrated_resource_object = installed_app_data.integrated_resources.find_by(remote_integratable_id: @remote_id, local_integratable_type: 'Helpdesk::Ticket')
  end

  def find_current_user_in_pagerduty(user_id)
    load_installed_app_data
    return if @app_config.nil? && @api_token.nil?
    options = {pd_domain: @app_config[:account], user_id: "#{user_id}", auth_token: @api_token}
    http_param = construct_params_for_http :get_user_by_id, options, true
    pd_obj = make_rest_call http_param
    res = JSON.parse(pd_obj[:text])
    return res && res["user"]["email"] if pd_obj[:status] == 200
  end

  def fetch_description_from_incident
    load_installed_app_data
    return if @app_config.nil? && @api_token.nil?
    options = {pd_domain: @app_config[:account], id: "#{@remote_id}", auth_token: @api_token}
    http_param = construct_params_for_http :get_incident, options, true
    pd_obj = make_rest_call http_param
    res = JSON.parse(pd_obj[:text])
    return res && res["incident"]["description"] if pd_obj[:status] == 200
  end

  def load_installed_app_data
    @installed_app_data = get_installed_app_data
    @app_config = get_installed_app_credentials
    @api_token = get_api_token
  end

  def create_fs_ticket_from_v3_payload(user_email, ticket_description = nil)
    user_prop = user_email ? get_user(user_email) : nil
    ticket_obj = create_ticket((@pd_ticket['title']), ticket_description, user_prop)
    add_note(ticket_obj, :assign, {user_email: user_email}) unless user_prop
    return ticket_obj
  end

  def triggered(msg)
    load_pd_and_fs_tickets(msg)
    pd_user_id = (msg['event']['data']['assignees']).empty? ? ((@pd_ticket && user_reference_agent?(msg['event'])) ? msg['event']['agent']['id'] : nil) : (msg['event']['data']['assignees'].first['id'])
    user_email = find_current_user_in_pagerduty(pd_user_id) if pd_user_id
    if ticket_already_created_in_fs(msg['event']['client'])
      create_mapping_with_fs_ticket(msg['event']['data']['id'], msg['event']['client']['url'])
    elsif @installed_app_data.configs[:inputs][:webhook_v2] == 'true' && (@pd_ticket.nil? || @ticket_id.nil?)
      ticket_description = fetch_description_from_incident
      ticket_description = "#{ticket_description.to_s}.#{get_description_from_incident_payload(msg['event']['agent']).to_s}" if msg['event']['agent'] && msg['event']['agent']['type'].include?('inbound_integration_reference')
      ticket_obj = create_fs_ticket_from_v3_payload(user_email, ticket_description)
      map_fs_and_pd_tickets(msg['event']['data']['id'], ticket_obj)
    end
  end

  def annotated(msg)
    integrated_resources = fetch_integrated_resources(msg["event"]["data"]["incident"]["id"]) if msg["event"] && msg["event"]["data"]["incident"]["id"]
    return unless integrated_resources
    ticket_obj = current_account.tickets.find_by(id: integrated_resources.local_integratable_id)
    note_key = Redis::RedisKeys.multi_key(:pagerduty_notes_sync, current_account.id, integrated_resources.local_integratable_id)
    note_created_at_time = get_others_redis_key(note_key)
    timestamp_value = DateTime.parse( msg["event"]["occurred_at"]).to_time.to_i
    return if note_created_at_time and note_created_at_time.to_i >= timestamp_value
    set_others_redis_key(note_key, timestamp_value, 1800)
    add_note(ticket_obj,  msg["event"]["data"]["content"])
  end

  def acknowledged(msg)
    integrated_resources = fetch_integrated_resources(msg["event"]["data"]["id"])
    ticket_obj = current_account.tickets.find_by(id: integrated_resources.local_integratable_id)
    user_email = find_current_user_in_pagerduty(msg["event"]["data"]["assignees"].first["id"])
    user_id = get_user(user_email)
    unless  user_id
      add_note(ticket_obj, 'acknowledge', { user_email: user_email })
    else
      assign_agent(ticket_obj, user_id)
    end
  end

  def unacknowledged(msg)
    fetch_associated_ticket_in_fs
    assign_agent(@ticket_obj, nil)
  end

  def resolved(msg)
    fetch_associated_ticket_in_fs
    @ticket_obj.update({status: ::Ticket::TicketField::TicketStatus::RESOLVED, skip_closure_rules: true})
  end

  def escalated(msg)
    delegated(msg, { esc_number: msg["event"]["data"]["number"], policy_name: msg["event"]["data"]["escalation_policy"]["summary"] })
  end

  def delegated(msg, options = {})
    load_pd_and_fs_tickets(msg)
    choice = options[:policy_name] ? "escalate" : "delegate"
    user_email = find_current_user_in_pagerduty(msg["event"]["agent"]["id"])
    options.merge!({user_email: user_email, policy_name: msg["event"]["data"]["escalation_policy"]["summary"], esc_name: msg["event"]["data"]["escalation_policy"]["summary"]}) if user_email
    ticket_obj = current_account.tickets.find_by(id: @ticket_id) if @ticket_id
    add_note(ticket_obj, choice, options) if ticket_obj
  end

  def fetch_integrated_resources(id)
    installed_app_data.integrated_resources.where(remote_integratable_id: id, local_integratable_type: 'Helpdesk::Ticket').first
  end

  def fetch_associated_ticket_in_fs
    integrated_resources = fetch_integrated_resources(msg["event"]["data"]["id"])
    @ticket_obj = current_account.tickets.find_by(id: integrated_resources.local_integratable_id)
  end
end
