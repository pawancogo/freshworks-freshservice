module Itil::Integrations::PagerdutyApi

	include Itil::Integrations::PagerdutyUtil::UpdateMethods
	include Itil::Integrations::PagerdutyUtil::ApiMethods
	include Itil::RedisKeys
  	include Redis::AlertRedis

	PAGERDUTY_API = {
		:update_event => {
			:method => "put",
			:domain => "https://api.pagerduty.com",
			:rest_url => "incidents",
			:content_type => "application/json",
			:Accept => "application/vnd.pagerduty+json;version=2",
			:custom_auth_header => "Token token=%{auth_token}"
		},
		:trigger_event => {
			:method => "post",
			:domain => "https://events.pagerduty.com/v2/enqueue",
			:content_type => "application/json"
		},
		:notable_type => {
			:method => "post",
			:domain => "https://api.pagerduty.com",
			:rest_url => "/incidents/%{incident_key}/notes",
			:content_type => "application/json",
			:Accept => "application/vnd.pagerduty+json;version=2",
			:custom_auth_header => "Token token=%{auth_token}" 
		},
		:get_user => {
			:method => "get",
			:domain => "https://api.pagerduty.com",
			:rest_url => "/users?query=%{user_email}",
			:Accept => "application/vnd.pagerduty+json;version=2",
			:custom_auth_header => "Token token=%{auth_token}"
		},
		get_user_by_id: {
			method: "get",
			domain: "https://api.pagerduty.com",
			rest_url: "/users/%{user_id}",
			Accept: "application/vnd.pagerduty+json;version=2",
			custom_auth_header: "Token token=%{auth_token}"
		},
		get_incident: {
			method: "get",
			domain: "https://api.pagerduty.com",
			rest_url: "/incidents/%{id}",
			Accept: "application/vnd.pagerduty+json;version=2",
			custom_auth_header: "Token token=%{auth_token}"
		}
	}

	ALERT_TYPES = {:urgent => "critical"}
	PD_STATUS = {:status => "success",:code => 201}


	def make_rest_call(params,ticket=nil,sync=false)
		http_request_proxy = HttpRequestProxy.new
	    res_data = http_request_proxy.fetch(params,nil)
		return res_data unless sync
		res_data = JSON.parse(res_data[:text])
		if res_data["status"] == PD_STATUS[:status]
			redis_key = Redis::RedisKeys.multi_key(:pagerduty_sync,ticket.account.id,res_data["dedup_key"])
			set_others_redis_key(redis_key,ticket.id)
	    end
	end

	def construct_params_for_http(method, options = {},auth = false )
		param = PAGERDUTY_API[method].clone #comment do some best way
		param.each do |k,v| param[k]= v%options end
		param[:custom_auth_header] = {"Authorization" => param[:custom_auth_header]} if auth
		param
	end

	def build_pagerduty_inc_body(ticket_obj,event,inc_key=nil)
		payload = {"summary" => "#{ticket_obj.subject}" , "source" => "#{AppConfig['app_name']}" , "severity" => ALERT_TYPES[:urgent]}
		body_hash = { "routing_key"=> "#{get_installed_app_credentials[:service_key]}","event_action"=> event} 
		body_hash.update({"incident_key"=> "#{inc_key}"}) if inc_key
		body_hash.update({"payload" => payload,"client_url" => "#{ticket_obj.to_liquid.url}","links" =>[ {"text" => "View in Freshservice","href" => "#{ticket_obj.to_liquid.url}"} ]}) if event == "trigger"
		body_hash
	end

end


