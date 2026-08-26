class Itil::Integrations::PagerdutyHandler < Struct.new(:params,:current_account,:installed_app_data)

	include Itil::RedisKeys
  	include Redis::AlertRedis
  	include Integrations::Constants
  	include Itil::Integrations::PagerdutyUtil::HandlerMethods

	attr_accessor :ticket,:response

	EVENT_LIST = ['incident.resolve','incident.acknowledge','incident.unacknowledge','incident.assign','incident.escalate','incident.delegate','incident.trigger']

	def notify
		begin
			if api_v3_payload?(params)
				Itil::Integrations::Pagerdutyv3Handler.new(params, current_account, installed_app_data).notify()
			else
				response_messages = params["messages"].is_a?(Array) ? params["messages"] : [params["messages"]]
				response_messages.each do |msg|
					if is_api_v2_payload?(msg)
						Itil::Integrations::Pagerdutyv2Handler.new(msg, current_account, installed_app_data).notify()
					else
						next unless msg["data"] && EVENT_LIST.include?(msg["type"])
						set_response_values msg
						ticket_id = @integrated_resource_object && @integrated_resource_object.local_integratable_id
						if @flag_key_value
							set_params(nil, msg)
							create_mapping
						elsif ticket_id
							ticket_obj = current_account.tickets.find_by(id: ticket_id)
							ticket_obj.disable_pagerduty = true
							set_params(ticket_obj, msg)
							send(msg["type"].split(".")[1]) if ticket_obj
						else
							set_params(nil, msg)
							create_and_sync_ticket unless skip_v1_incident_payload(msg)
						end
					end
				end
			end
		rescue => e
			Rails.logger.info "Error  :::::::::::::: #{e}"
			NewRelic::Agent.notice_error(e, {:response_data => response_messages})
		end
	end

	private

	def skip_v1_incident_payload(msg)
		(msg["type"] == 'incident.trigger' && installed_app_data.configs[:inputs][:webhook_v2] == 'true')
	end

	def is_api_v2_payload? (msg)
		msg["event"].present? ? true : false
	end

	def api_v3_payload?(msg)
		msg['event']['event_type'].present? ? true : false if msg['event']
	end

	def acknowledge #tested
		user_email = response["data"]["incident"]["assigned_to_user"]["email"]
		user_id = get_user user_email
		unless  user_id
			add_note(ticket,"#{__method__}",{:user_email => user_email})
		else
			assign_agent(ticket,user_id)
		end
	end

	def resolve  #tested
		ticket.update({status: ::Ticket::TicketField::TicketStatus::RESOLVED,skip_closure_rules: true})
		redis_key = Redis::RedisKeys.multi_key(:pagerduty_resolved,current_account.id,ticket.id)
		remove_others_redis_key(redis_key)
	end

	def assign 
		user_prop = get_user_id_email
		user_prop[:user_id] ? assign_agent(ticket,user_prop[:user_id]) : add_note(ticket,"#{__method__}".to_sym,{:user_email => user_prop[:user_email]})
	end

	def get_user_id_email
		{:user_email => response["data"]["incident"]["assigned_to_user"]["email"],:user_id => get_user(response["data"]["incident"]["assigned_to_user"]["email"])}
	end

	def escalate #ticket,response #tested
			delegate({:esc_number => response["data"]["incident"]["number_of_escalations"],:policy_name => response["data"]["incident"]["escalation_policy"]["name"]})
	end

	def delegate options={}#ticket,response, #tested
		options.merge!({:esc_name => response["data"]["incident"]["escalation_policy"]["name"], :user_email => response["data"]["incident"]["assigned_to_user"]["email"]})
		choice = options[:policy_name] ? "escalate" : "#{__method__}"
		add_note(ticket,choice,options)
	end

	def unacknowledge #ticket,response
		assign_agent(ticket,nil)
			#ticket.update_attribute("responder_id",nil)
	end

	def create_and_sync_ticket #response
		user_prop = get_user_id_email
		inc_key = response["data"]["incident"]["incident_key"]
		ticket_desc = "#{I18n.t('integrations.pagerduty.ticket_description', :service_name => response["data"]["incident"]["service"]["name"],:incident_url => response["data"]["incident"]["trigger_details_html_url"])}"
		ticket_obj = create_ticket (response["data"]["incident"]["trigger_summary_data"]["subject"] || response["data"]["incident"]["trigger_summary_data"]["description"]) ,ticket_desc,user_prop[:user_id]
		add_note(ticket_obj,:assign,{:user_email => user_prop[:user_email]}) unless user_prop[:user_id]
		ticket_obj.disable_pagerduty = true
		store_response_into_db @remote_id,ticket_obj,inc_key
	end

	def create_mapping
		ticket_obj = current_account.tickets.find_by(id: @flag_key_value)
		remove_others_redis_key @flag_key
		user_email = response["data"]["incident"]["assigned_to_user"]["email"]
		inc_key = response["data"]["incident"]["incident_key"]
		#remote_id = response["data"]["incident"]["id"]
		user_id = get_user user_email
		user_id ? assign_agent(ticket_obj,user_id) : add_note(ticket_obj,:assign,{:user_email => user_email}) 
		store_response_into_db(@remote_id,ticket_obj,inc_key)
	end

	def trigger #ticket,response
		return
	end

	def set_params ticket=nil,response=nil
		@ticket = ticket if ticket
		@response = response if response
	end

	def set_response_values msg
		@remote_id = msg["data"]["incident"]["id"]
		@flag_key = msg["data"]["incident"]["incident_key"] && Redis::RedisKeys.multi_key(:pagerduty_sync,current_account.id,msg["data"]["incident"]["incident_key"])
		@flag_key_value = @flag_key && get_others_redis_key(@flag_key)
		@integrated_resource_object = installed_app_data.integrated_resources.where(remote_integratable_id: @remote_id, local_integratable_type: 'Helpdesk::Ticket').first unless @flag_key_value
	end
end
