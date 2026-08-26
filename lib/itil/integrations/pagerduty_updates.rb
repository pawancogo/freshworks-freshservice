module Itil::Integrations::PagerdutyUpdates

	include Itil::Integrations::PagerdutyUtil::UpdateMethods
	include Itil::Integrations::PagerdutyApi
	include Itil::RedisKeys
  	include Redis::AlertRedis

	RESOURCE = {:status => :status, :notable_type => :body, :spam => :spam, :deleted => :deleted}

	HANDLE_STATUS = [::Ticket::TicketField::TicketStatus::RESOLVED,::Ticket::TicketField::TicketStatus::CLOSED]

	CHECK_FOR_UPDATE = {Helpdesk::Ticket=>[:status,:deleted,:spam],Helpdesk::Note =>[:notable_type]} # add #responder_id to Helpdesk ticket hash to capture agent change

	def trigger_event_to_pagerduty(params)
		http_params = construct_params_for_http(:trigger_event)
	    http_params[:body] = build_pagerduty_inc_body(params[:act_on],"trigger").to_json
	    inte_id = get_mapped_integrated_resource params[:act_on]
	    res_data = make_rest_call(http_params,params[:act_on],true) unless inte_id
	end

	def trigger_updates_to_pagerduty params
		@user = Account.current.users.find_by(id: params[:args][:current_user_id])
		@redis_val = get_mapped_integrated_resource params[:act_on]
		@associated_inc = @redis_val && @redis_val['remote_id']
		changes = params[:args][:model_changes] || params[:act_on]
		return unless @associated_inc 
		begin
			load_linked_data
			CHECK_FOR_UPDATE[Object.const_get(params[:args][:act_on_class])].each {|check_prop|
			 	next unless changes[check_prop].present? || changes[check_prop.to_s].present?
			 	data = changes.is_a?(Hash) ? changes[check_prop.to_s][1] : changes.send(RESOURCE[check_prop])
				send("handle_#{check_prop}",data,params) 
			}
		rescue => e
			NewRelic::Agent.notice_error(e,{:custom_params => {:event => params[:args][:event]}})
		end
	end

	protected

	def handle_spam changes,args
		handle_deleted changes,args
	end

	def handle_deleted deleted,args
		return unless deleted
		handle_notable_type(I18n.t("integrations.pagerduty.status_from_fs", status_name: "Deleted/Marked as spam"), args)
		body_obj = '{"incidents": [{"id": %{id}, "type": %{type}, "status": %{status}}]}' % {:id => "#{@redis_val['remote_id'].to_json}",:type => "incident_reference".to_json,:status => "resolved".to_json}
		http_param = construct_params_for_http(:update_event,@data_hash,true).merge!({:body => body_obj})
		http_param[:custom_auth_header].update({"From" => "#{@user.email}"})
		redis_key = Redis::RedisKeys.multi_key(:pagerduty_resolved,Account.current.id,args[:act_on].id)
		remove_others_redis_key(redis_key)
		make_rest_call http_param
	end

	def handle_notable_type note_body,args
		pd_user_id = find_current_user_in_pagerduty
		return unless pd_user_id
		ticket_id = args[:act_on].is_a?(Helpdesk::Ticket) ? args[:act_on].id : args[:act_on].notable_id
		note_key = Redis::RedisKeys.multi_key(:pagerduty_notes_sync, Account.current.id, ticket_id)
		timestamp_value = Time.now.utc.to_i + 5
		body_obj = '{ "note": { "content": %{body} } }' % { body: "#{note_body.to_json}" }
		http_param_note = construct_params_for_http(:notable_type,@data_hash,true).merge!({:body => body_obj})
		http_param_note[:custom_auth_header].update({"From" => "#{@user.email}"})
		set_others_redis_key(note_key, timestamp_value, 10)
		res_data = make_rest_call http_param_note
		return unless res_data[:status] != PD_STATUS[:code]
		remove_others_redis_key(redis_key)
	end

	def handle_status current_status,args
		status_name = Helpdesk::TicketStatus.status_names_by_key(Account.current)[current_status]
		if HANDLE_STATUS.include?(current_status)
			body_obj = '{"incidents": [{"id": %{id}, "type": %{type}, "status": %{status}}]}' % {:id => "#{@redis_val['remote_id'].to_json}",:type => "incident_reference".to_json,:status => "resolved".to_json}
			http_param = construct_params_for_http(:update_event,@data_hash,true).merge!({:body => body_obj})
			http_param[:custom_auth_header].update({"From" => "#{@user.email}"})
			redis_key = Redis::RedisKeys.multi_key(:pagerduty_resolved,Account.current.id,args[:act_on].id)
			remove_others_redis_key(redis_key)
			make_rest_call http_param
		else
			handle_notable_type(I18n.t("integrations.pagerduty.status_from_fs", status_name: status_name), args)
		end
		
	end

	def find_current_user_in_pagerduty
		return unless (@user && @user.agent?)
		options = {:pd_domain => @app_data[:account],:user_email => "#{@user.email}",:auth_token => @api_token}
		http_param = construct_params_for_http :get_user,options,true
		pd_obj = make_rest_call http_param
		JSON.parse(pd_obj[:text])["users"][0] && JSON.parse(pd_obj[:text])["users"][0]["id"]
	end

	def load_linked_data
		@api_token = get_api_token
		@app_data = get_installed_app_credentials
		@data_hash = {:pd_domain => @app_data[:account],:incident_key => "#{@associated_inc}",:auth_token => @api_token}
	end

end