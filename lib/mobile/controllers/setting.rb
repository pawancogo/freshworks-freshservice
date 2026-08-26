module Mobile::Controllers::Setting
	include Mobile::Controllers::JwsHelper
	include Admin::BusinessRulesHelper
  include Mobile::Controllers::MobileLoginDetail

	AGENT_MOBILE_MENU_ITMES = [:tasks, :approvals]
	REQUESTER_MOBILE_MENU_ITMES = [:approvals]

	def mobile_configurations
        response_hash = construct_mobile_config
        render json: response_hash
	end

	def mobile_configurations_v2
		response_hash = construct_mobile_config(true)
        render json: response_hash
	end

	def mobile_filter_count		
		counts_hash  = {}
		mobile_menu_items = current_user.is_agent ? AGENT_MOBILE_MENU_ITMES : REQUESTER_MOBILE_MENU_ITMES
    	mobile_menu_items.each do |element|
      		counts_hash[element] = {
        		:count => filter_count(element)
      		}
    	end    
    	render :json => counts_hash
	end

  def consume_daypass
		is_granted = daypass_granted?
		if is_granted || current_account.day_pass_config.grant_day_pass(current_user, {"controller":'mobile', "action": 'day_pass'})
			render json: { success: true }
		else
			render json: { daypass_not_available: true }
		end
	end

  def daypass
		render json: { is_daypass_consumed: daypass_granted? }
	end

	private

	def daypass_granted?
		!!Time.use_zone(TimeZone.find_time_zone) { current_user.day_pass_granted_on }
	end

	def construct_mobile_config(esm_endpoint = false)
			store_details_for_app_user(current_user)
			attestation = (request.headers['jws-token'] && request.headers['HTTP_HOST']) ? verify_jwt_tokens(request.headers['jws-token'], request.headers['HTTP_HOST']) : {}
			user_details = contact_details(current_user)
			user_zone = TimeZone.find_time_zone
			user_details['isOccasionalAgent'], user_details['isDaypassConsumed'] = current_user.occasional_agent?, Time.use_zone(user_zone) { !!current_user.day_pass_granted_on }
			{ userdetail: current_user.as_config_json({esm_v2_endpoint: esm_endpoint}).merge({user_properties: user_details }).merge(current_account.as_config_json), config_meta: config_meta, attestation: attestation, custom_translations: CustomTranslate.module_names_for_mobile }
		end

		def filter_count(element)
			case element				
				when :tasks
					return current_account.itil_tasks.non_completed_tasks.where(owner_id: current_user.id).count
				when :approvals		
					return current_account.approvals.all_approvals(current_user.id).requested_approvals.count			
			end
		end

    def asset_attachment_properties
      {
        is_attach_ci_visible: (Account.current.features_included?(FeatureConstants::CMDB) && Helpdesk::TicketField.is_attach_ci_visible?(Account.current)),
        portal_ci_search_enabled: (Account.current.features_included?(FeatureConstants::CMDB) && Helpdesk::TicketField.portal_ci_search_enabled?(Account.current))
      }
    end

    def whitelisted_attachment_properties
    	{
    		whitelisted_extensions_enabled: true,
    		whitelisted_extensions: Account.current.whitelisted_attachment_extensions,
    		allow_empty_extensions: Account.current.allow_empty_extension?
    	}
    end

    def config_meta
      meta = {
      	iris_notification_url: IrisNotificationsConfig['host'],
        user_fields: user_contact_data(current_user),
        asset: asset_attachment_properties,
        workspace_details: WorkspaceBlueprint.render_as_hash(current_account.workspaces.includes(:workspace_logo), { view: :private_api, root: 'workspaces'}),
        attachment: whitelisted_attachment_properties
      }
      meta[:form_field_data] = { ticket: { req_workspace_visibility: Helpdesk::TicketField.show_ws_field? } }
      meta
	end

  def user_contact_data(user)
		details = []
		Account.current.contact_form.public_contact_fields_from_cache.each do |field|
			details << { name: field.name,
									 value: user.try(field.name),
									 is_default_field: field.default_field?,
									 dom_type: field.dom_type,
									 field_type: field.field_type }
		end
		details
	end
end
