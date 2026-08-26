module Itil::Integrations::PagerdutyUtil
	
	module AppMethods
		def get_installed_app_data #handler,
			Account.current.installed_app_data("pagerduty")
		end
	end

	module UpdateMethods
		
		include AppMethods

		def get_installed_app_credentials #updates,api
			app_data = get_installed_app_data
			app_data.user_credentials.first.auth_info if app_data
		end

		def get_mapped_integrated_resource obj=self #updates,api
			ticket_id = obj.is_a?(Helpdesk::Ticket) ? obj.id : obj.notable_id
			redis_key = Redis::RedisKeys.multi_key(:pagerduty_resolved,Account.current.id,ticket_id)
			val = get_others_redis_key(redis_key)
			redis_value = val && JSON.parse(val)
		end
		
	end

	module ApiMethods
		
		include AppMethods

		def get_api_token #api
			get_installed_app_data.configs[:inputs][:api_key]
		end

	end

  module HandlerMethods

		include AppMethods

		def get_auth_key #handler
			get_installed_app_data.configs[:inputs][:auth_key]
		end

		def store_response_into_db(remote_id, ticket, pd_inc_key = nil)
			installed_app = installed_app_data
			remote_data = {integrated_resource: {remote_integratable_id: remote_id, installed_application_id: installed_app.id, account: current_account, local_integratable_id: ticket.id, local_integratable_type: Helpdesk::Ticket.name}, 'application_id' => installed_app.application.id}
			Integrations::IntegratedResource.createResource(remote_data)
			redis_key = Redis::RedisKeys.multi_key(:pagerduty_resolved, current_account.id, ticket.id)
			redis_val = {remote_id: remote_id, pd_inc_key: pd_inc_key}
			set_others_redis_key(redis_key, redis_val.to_json)
		end

		def create_ticket(subject, description, responder_id = nil) # handler
			ticket_obj = Account.current.tickets.new(source: TicketConstants::SOURCE_KEYS_BY_NAME["pagerduty"],
											subject: subject,
											email: Account.current.system_user_from_cache.email,
											responder_id: responder_id,
											ticket_body_attributes: {description: description, description_html: description})
			ticket_obj.save_ticket!
			ticket_obj
		end

		def get_user user_email 
			user = Account.current.technicians.where({:email => user_email}).select("id").first
			user && user.id
		end

		def assign_agent ticket,user_id 
			ticket.update_attribute("responder_id",user_id)
		end


		def add_note ticket,type,options={}
			body = (options.present?) ? I18n.t("integrations.pagerduty.#{type}",**options) : type
			note_obj = ticket.notes.new(note_body_attributes: {body: body, body_html: body}, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"], user_id: Account.current.system_user_from_cache.id, incoming: true, private: true)
			note_obj.disable_pagerduty = true 
			note_obj.save_note!
		end

    def user_reference_agent?(event_payload)
      event_payload['agent'] && (event_payload['agent']['type'] == 'user_reference')
    end

    def ticket_already_created_in_fs(client)
      return unless client
      client_url = client['url'].presence || client['client_url'].presence
      client_url && client_url.include?(current_account.host) && client_url.include?("/tickets/")
    end

    def get_description_from_incident_payload(agent_data)
      "#{I18n.t('integrations.pagerduty.description_through_integration',  integration_name: agent_data['summary'], integration_url: agent_data['html_url'] )}"
    end

    def create_mapping_with_fs_ticket(remote_id, client_url)
      fs_display_id = client_url.split('/').last.to_i
      ticket_obj    = current_account.tickets.find_by(display_id: fs_display_id)
      map_fs_and_pd_tickets(remote_id, ticket_obj)
    end

    def map_fs_and_pd_tickets(remote_id, ticket_obj)
      return unless ticket_obj
      store_response_into_db(remote_id, ticket_obj)
      set_others_redis_key(Redis::RedisKeys.multi_key(:pagerduty_sync, current_account.id, remote_id), ticket_obj.id, 1800)
    end
  end
end
