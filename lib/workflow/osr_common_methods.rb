# frozen_string_literal: true

module Workflow::OsrCommonMethods
  include Itil::OrchestrationServerConstants
  include Va::OrchestrationConstants
  include Redis::OthersRedis

  def callback_header(callback_params)
    action_type = callback_params.delete(:node_type)
    exp = (Time.now + 15.minutes).to_i
    node_type = (action_type == 'webrequest') ? WEBREQUEST_ISSUER : ISSUER
    payload = {iss: node_type, exp: exp}
    mkp_service_auth_token = JWT.encode(payload, AuthHelper.get_service_secret(node_type))
    callback_params.merge!({ Authorization: "Token #{mkp_service_auth_token}" })
  end

  def consumer_request_call(url, payload = {})
    FreshRequest::Client.new(
      api_endpoint: url,
      headers: OSR_AUTH_KEY,
      payload: payload.to_json,
      circuit_breaker: WF_ACTION_CB,
      conn_timeout: WF_ACTION_TIMEOUT,
      read_timeout: WF_ACTION_TIMEOUT
    )
  end

  def deleted_osr?(osr_name)
    key = Itil::RedisKeys::WF_OSR % { account_id: Account.current.id }
    return !is_others_redis_sismember?(key, osr_name)
  end

  # New Orchestration Flow Flint Req URL formation for timeout issue .
  def orchestration_url_formation(params)
    osr_name = params.dig(:osr_config, 'name')
    current_account_id = osr_name.present? ? Account.current.id : DEFAULT_ACCOUNT_ID
    app_name = params[:app_name].presence || params[:name]
    flint_url = FLINT_ORCH_REQ % {account_id: current_account_id, app_name: app_name, action_name: params[:value]}
    flint_url = "#{flint_url}?osr_name=#{osr_name}" if osr_name
    return flint_url
  end

  def hagrid_orchestration_url_formation(params)
    app_name = params[:app_name].presence || params[:name]
    HAGRID_ORCH_URL % { app_name: app_name, action_name: params[:value]}
  end

  def set_hidden_event(evaluate_on, node)
    hidden_event = fetch_hidden_event(node.wf_node)
    Rails.logger.info("WORKFLOW::WEBREQUEST::ENQUEUEING Hidden Event id :: #{hidden_event&.id} and account_id: #{Account.current.id}")
    return unless hidden_event
    Current.wf_locked = hidden_event.id
  end

  def fetch_module_wf_event_id(entity, wf_event_id = :wf_event_id)
    if entity.is_a?(Helpdesk::Ticket)
      entity = entity.schema_less_ticket
      wf_event_id = Helpdesk::SchemaLessTicket.wf_event_id
    end
    return entity, wf_event_id
  end

  def request_params(app_params, node_type)
    wf_event_trigger_ids = (Current.wf_event_trigger_ids.present? ? Current.wf_event_trigger_ids.to_json : nil)
    user_agent = ((app_params[:headers] && app_params.dig(:headers, 'User-Agent').present?) && wf_event_trigger_ids.blank?) ? "#{app_params.dig(:headers, 'User-Agent')} Freshdesk" : 'Freshdesk'
    wf_event_params = {'User-Agent' => user_agent}
    wf_event_params['Automator-Event'] = wf_event_trigger_ids if wf_event_trigger_ids.present?
    wf_event_params['Wf-Process-ID'] = Current.wf_process_id if Current.wf_process_id
    wf_event_params.merge!({node_type: node_type})
  end

  private

  def fetch_hidden_event(node_id)
    wf_node = next_node(node_id)
    workflow.events.find_by(wf_node: wf_node) if wf_node
  end

  def event_context_param(node)
    Account.current.wf_seamless_exe? && Current.wf_main_event && fetch_hidden_event(node.wf_node).present?
  end
end
