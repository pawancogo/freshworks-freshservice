module Integrations::ApplicationsHelper
	include Marketplace::ApiHelper
  include Marketplace::Constants
	
	def helpdesk_placeholders #To do.. i18n
	    place_holders = {
	      :tickets => [
	                      ['{{ticket.id}}',           'Ticket ID' ,       '',        'ticket_id'],
	                      ['{{ticket.subject}}',          'Subject',          '',        'ticket_subject'],
	                      ['{{ticket.description}}',      'Description',        '',         'ticket_description'],
	                      ['{{ticket.url}}',          'Ticket URL' ,            'Full URL path to ticket.',         'ticket_url'],
	                      ['{{ticket.public_url}}',          'Public Ticket URL' ,            'URL for accessing the tickets without login',          'ticket_public_url'],
	                      ['{{ticket.portal_url}}', 'Product specific ticket URL',  'Full URL path to ticket in product portal. Will be useful in multiple product/brand environments.',          'ticket_portal_url'],
	                      ['{{ticket.due_by_time}}',      'Due by time',        '',          'ticket_due_by_time'],
	                      ['{{ticket.tags}}',           'Tags',           '',         'ticket_tags'],
	                      ['{{ticket.latest_public_comment}}',  'Last public comment',  '',         'ticket_latest_public_comment'],
	                      ['{{ticket.group.name}}',       'Group name',       '',          'ticket_group_name'],
	                      ['{{ticket.agent.name}}',       'Agent name',       '',        'ticket_agent_name'],
	                      ['{{ticket.agent.email}}',      'Agent email',        "",         'ticket_agent_email'],
	                      ['{{ticket.requester.name}}',     'Ticket Requester name',       '',         'ticket_requester_name'],
	                      ['{{ticket.requester.firstname}}' , 'Ticket Requester first name', '',          'ticket_requester_firstname'],
	                      ['{{ticket.requester.lastname}}' , 'Ticket Requester last name', '',           'ticket_requester_lastname'],
	                      ['{{ticket.from_email}}',    'Ticket Requester email',      "",         'ticket_requester_email'],
	                      ['{{ticket.requester.phone}}', 'Requester phone number',   "",       'ticket_requester_phone'],
	                      # ['{{ticket.requester.email}}', 'Contact Primary email', "", 'contact_primary_email'],
	                      ['{{ticket.requester.address}}', 'Requester address',   "",       'ticket_requester_address'],
	                      ['{{ticket.department}}', msp_content_change('dispatch.ticket_department'),  '', 'ticket_department_name']
	                    ],
	      :ticket_fields => [
	                      ['{{ticket.status}}',         'Status' ,          '',         'ticket_status'],
	                      ['{{ticket.priority}}',         'Priority',         '',        'ticket_priority'],
	                      ['{{ticket.source}}',         'Source',           'The source channel of the ticket.',        'ticket_source'],
	                      ['{{ticket.ticket_type}}',      'Ticket type',        '',         'ticket_type'],
	                    ],
	      :helpdesk => [
	                      ['{{service_desk_name}}', 'Service Desk name', '',         'helpdesk_name'],
	                      ['{{ticket.portal_name}}', 'Product portal name', 'Product specific portal name in multiple product/brand environments.',        'ticket_portal_name'],
	                      ['{{ticket.product_description}}', 'Product description', 'Product specific description in multiple product/brand environments.',         'ticket_product_description']
	                    ]
	    }
	    place_holders[:ticket_fields].concat(urgency_impact_placeholders) if current_account.urgency_impact_present?
	    place_holders[:ticket_fields] << construct_category_field_placeholders(:ticket) if current_account.features_included?(:default_category)

	    # Custom Field Placeholders
	    Workspace.current.ticket_fields.custom_fields.includes([:picklist_values, :flexifield_def_entry, :nested_ticket_fields]).each do |custom_field|
	      nested_vals = []
	      custom_field.nested_ticket_fields.each { |nested_field|
	      	name = nested_field.name[0..nested_field.name.rindex('_')-1]
	      	nested_vals << ["{{ticket.#{name}}}", nested_field.label, "", "ticket_#{name}"]
	      }
	      name = custom_field.name[0..custom_field.name.rindex('_')-1]
	      place_holders[:ticket_fields] << ["{{ticket.#{name}}}", custom_field.label, "", "ticket_#{name}", { :nested => nested_vals }]
	    end

	    # Survey Placeholders
	    place_holders[:tickets] << ['{{ticket.satisfaction_survey}}', 'Satisfaction survey',
	                      'Includes satisfaction survey.', 'ticket_satisfaction_survey'
	                      ] if current_account.features?(:surveys)
	    place_holders[:tickets] << ['{{ticket.surveymonkey_survey}}', 'Surveymonkey survey',
	                      'Includes text/link to survey in Surveymonkey', 'ticket_suverymonkey_survey'
	                      ] if Integrations::SurveyMonkey.placeholder_allowed?(current_account)
	    place_holders
  	end

	def change_place_holders
	    place_holders = {
	    	:changes => [
	        ['{{change.id}}',           'Change ID' ,       'Unique Change ID.',        'change_id'],
	        ['{{change.subject}}',          'Subject',          'Change subject.',        'change_subject'],
	        ['{{change.description}}',      'Description',        'Change description.',         'change_description'],
	        ['{{change.url}}',          'Change URL' ,            'Full URL path to Change.',         'change_url'],
	        ['{{change.requester.name}}',     'Change Requester name',       'Name of the requester who raised the Change.',         'change_requester_name'],
	        ['{{change.requester.email}}',    'Change Requester email',      "Email of the requester who raised the Change.",         'change_requester_email'],
	        ['{{change.agent.name}}',       'Change Agent name',       "Change's Agent Name",        'change_agent_name'],
      		['{{change.planned_start_date}}', 'Planned Start Date', 'Change planned start date', 'planned_start_date'],
      		['{{change.planned_end_date}}', 'Planned End Date', 'Change planned end date', 'planned_end_date']
	    	],
	    	:change_fields => [
	    		['{{change.status}}',         'Status' ,          'Change status.',         'change_status'],
		        ['{{change.impact}}',         'Impact' ,          'Change impact.',         'change_impact'],
		        ['{{change.priority}}',         'Priority',         'Change priority.',        'change_priority'],
		        ['{{change.risk}}',      'Change Risk',        'Change Risk',          'change_risk'],
		        ['{{change.type}}',      'Change Type',        "Change's Type",          'change_type'],
		        ['{{change.approval_status}}', 'Change Approval Stautus', "Change's Approval Status", 'change_approval_status'],
		        ['{{change.department}}', msp_content_change('itil.change.placeholder.change_department'),  msp_content_change('itil.change.placeholder.change_department_title'), 'change_department_name'],
		        ['{{change.group.name}}', 'Group Name', 'Change Group Name' 'change_group']
	    	]
	      }
	      place_holders[:change_fields] << construct_category_field_placeholders(:change) if current_account.features_included?(:default_category)

	      Workspace.current.change_fields.visible.custom_fields.each do |custom_field|
	        name = custom_field.name[0..custom_field.name.rindex('_')-1]
	        place_holders[:change_fields] << ["{{change.#{name}}}", custom_field.label, "#{custom_field.label} (Custom Field)", "change_#{name}"] unless name == "type"
	      end
	      place_holders
	end

	def problem_place_holders
	    place_holders = {
	    	:problems => [
	        ['{{problem.id}}',           'Problem ID' ,       'Unique Problem ID.',        'problem_id'],
	        ['{{problem.subject}}',          'Subject',          'Problem subject.',        'problem_subject'],
	        ['{{problem.description}}',      'Description',        'Problem description.',         'change_description'],
	        ['{{problem.url}}',          'Problem URL' ,            'Full URL path to Problem.',         'change_url'],
	        ['{{problem.requester.name}}',     'Problem Requester name',       'Name of the requester who raised the Problem.',         'problem_requester_name'],
	        ['{{problem.requester.email}}',    'Problem Requester email',      "Email of the requester who raised the Problem.",         'problem_requester_email'],
	        ['{{problem.agent.name}}',       'Problem Agent name',       "Problem's Agent Name",        'problem_agent_name']
	    	],
	    	:problem_fields => [
	    		['{{problem.status}}',         'Status' ,          'Problem status.',         'problem_status'],
		        ['{{problem.impact}}',         'Impact' ,          'Problem impact.',         'problem_impact'],
		        ['{{problem.priority}}',         'Priority',         'Problem priority.',        'problem_priority'],
		        ['{{problem.dueby}}',      'Problem Due By',        'Problem DueBy',          'problem_dueby'],
		        ['{{problem.department}}', msp_content_change('itil.problem.placeholder.problem_department'),  msp_content_change('itil.problem.placeholder.problem_department_title'), 'problem_department_name'],
		        ['{{problem.group.name}}', 'Group Name', 'Problem Group Name' 'problem_group']
	    	]
	      }
	      place_holders[:problem_fields] << construct_category_field_placeholders(:problem) if current_account.features_included?(:default_category)

	      Workspace.current.problem_fields.visible.custom_fields.each do |custom_field|
	        name = custom_field.name[0..custom_field.name.rindex('_')-1]
	        place_holders[:problem_fields] << ["{{problem.#{name}}}", custom_field.label, "#{custom_field.label} (Custom Field)", "problem_#{name}"] unless name == "type"
	      end
	      place_holders
	end

	def requester_place_holders
		place_holders = {
			:requesters => [
				['{{requester.id}}', 'Requester ID', 'ID of the requester', 'requester_id'],
				['{{requester.name}}', 'Requester Name', 'Name of the requester', 'requester_name' ],
				['{{requester.email}}', 'Requester Email', 'Email of the requester','requseter_email']
			]
		}
	place_holders
	end

	def service_requester_place_holders
		place_holders={
			:items=> [
				['{{item.name}}','Item Name','Name of the item/service','item_name'],
				['{{item.cost}}','Item Cost','Cost of the item','item_cost'],
				['{{item.category_name}}','Category Name','','item_category_name'],
				['{{item.delivery_time}}','Delivery Time In Hrs','Delivery time for the item','item_delivery_time']

			]
		}
	end

	def asset_placeholders
	# hash value holds the display placeholder, display name, hover desc and id name for the enclosing element
	msp_mode, method_name = msp_enabled? ? ['Company Name', 'company_name' ] : ['Department Name', 'department_name']
    place_holders={
      :assets=> [
        ['{{asset.name}}','Asset Name','Name of the asset','asset_name'],
        ['{{asset.ci_type_name}}','Asset Type','Type of the asset','asset_ci_type_name'],
        ['{{asset.description}}','Description','Asset Description','asset_description'],
        ['{{asset.cost}}','Cost','Cost of the Asset','asset_cost']
      ],
      :asset_fields=> [
      	['{{asset.impact}}','Impact','Business Impact of the asset','asset_impact'],
      	['{{asset.location_name}}','Location','Location of the asset','asset_location'],
        ['{{asset.used_by_name}}','Used by (Name)',"Name of the asset's user",'asset_used_by_name'],
        ['{{asset.used_by_email}}','Used by (Email)',"Email of the asset's user",'asset_used_by_email'],
        ['{{asset.managed_by_name}}','Managed by (Name)',"Name of the asset's Manager",'asset_managed_by_name'],
        ['{{asset.managed_by_email}}','Managed by (Email)',"Email of the asset's Manager",'asset_managed_by_email'],
        ["{{asset.#{method_name}}}", msp_mode, msp_mode,"asset_#{method_name}"]
      ]
    }
  end

	def freshplug_enabled?
		current_account.features_included?(:freshplug_plugin)
	end

	def yammer_enabled?
		current_account.features_included?(:yammer_plugin)
	end

	def list_options
		if feature?(:itil_modules)
			list = [['New Ticket Page','helpdesk_tickets_new_page_side_bar'],['Ticket View page','helpdesk_tickets_show_page_side_bar'],["#{msp_enabled? ? 'Contact' : 'Requester'} View page",'contacts_show_page_side_bar'],['Problem View page','itil_problem_show_page_side_bar'],['Change View page','itil_change_show_page_side_bar'],['New Change Page','itil_change_new_page_side_bar'], ['Edit Change Page','itil_change_edit_page_side_bar'], ["New Asset Page",'asset_new_page_side_bar'], ['Asset View Page','asset_show_page_side_bar']]
		else
			list=[['New Ticket Page','helpdesk_tickets_new_page_side_bar'],['Ticket View page','helpdesk_tickets_show_page_side_bar'],["#{msp_enabled? ? 'Contact' : 'Requester'} View page",'contacts_show_page_side_bar']]
		end

		if current_account.features_included?(:service_catalog)
			list.insert(1,['Request Item Dialog','helpdesk_service_request_page_side_bar'])	
		end
		list
	end

  # Marketplace


  def is_uninstall_in_progress?(installed_ext)
      installed_ext['state'] == UNINSTALL_IN_PROGRESS
  end


  def show_edit?(app_name)
    Integrations::Constants::NON_EDITABLE_APPS.exclude?(app_name)
  end

  def is_oauth_app?(extension)
    extension["features"].present? and extension['features'].include?('oauth')
  end

  def has_oauth_iparams?(extn=nil)
    extension = extn || @extension
    extension["features"].present? and extension['features'].include?('oauth_iparams')
  end

  def is_iframe_app?(extension)
    extension["features"].present? and extension['features'].include?('iframe_settings')
  end

  def generate_mkp_update_button(extension, installation_details)
    if is_oauth_app?(extension)
	    if has_oauth_iparams?(extension)
	      update_url = admin_marketplace_installed_extensions_new_oauth_iparams_path(extension['extension_id'], extension['version_id'])
	      update_params = { "type" => extension['type'], "installation_type" => "settings",
	        "display_name" => extension['display_name'], "installed_version" =>  installation_details['version_id']}
	      update_button_class = "update"
	    else
	      update_url = admin_marketplace_installed_extensions_oauth_install_path(extension['extension_id'], extension['version_id'])
	      update_params = {}
	      update_button_class = "update-oauth"
	    end
    else
    	update_params = { "type" => extension['type'], "installation_type" => "update", "display_name" => extension['display_name'],
                      "installed_version" => installation_details['version_id'] }
	    update_url = admin_marketplace_installed_extensions_new_configs_path(extension['extension_id'], extension['version_id'])
	    update_button_class = "update appUpdate"
    end
    if is_iframe_app?(extension)
        update_url = admin_marketplace_installed_extensions_reinstall_path(extension['extension_id'])
        update_button_class = "install-btn"
        method = "put"
    end
    link_to "<span class='#{font_class('download1', 18)}'></span>".html_safe, "#",
      "data-url"=> "#{update_url}?#{update_params.to_query}",
      :class => "btn-settings #{update_button_class} tooltip", "data-original-title" => t('integrations.update'), "data-developedby"=> extension['account'],
      "data-method" => (method.blank? ? nil : method)
  end

  def generate_mkp_edit_button(extension, installation_details)
  	enable_settings = true
    edit_params = { "type" => extension['type'], "installation_type" => "settings", "display_name" => extension['display_name'] }
    edit_url = admin_marketplace_installed_extensions_edit_configs_path(installation_details['extension_id'], installation_details['version_id'])
    edit_button_class = "update"
    if is_oauth_app?(extension)
        if installation_details['configs'].except("access_token", "refresh_token").blank?
          enable_settings = false 
        end
    elsif is_iframe_app?(extension)
      edit_url = admin_marketplace_installed_extensions_iframe_configs_path(installation_details['extension_id'], installation_details['version_id'])
      edit_button_class = "update-iframe-settings"
    end 
    if enable_settings
	    link_to "<span class='#{font_class('settings1', 18)}'></span>".html_safe, "#",
	    "data-url"=> "#{edit_url}?#{edit_params.to_query}",
	    :class => "btn-settings #{edit_button_class} tooltip", "data-original-title" => t('application.tooltip.settings'), "data-developedby" => extension['account']
	end
  end

	private

	def category_field_placeholders mod
		[
		  ["{{#{mod}.category}}", "#{I18n.t("#{mod}_fields.fields.category")}",  '', "#{mod}_category"],	
		  ["{{#{mod}.sub_category}}", "#{I18n.t("#{mod}_fields.fields.sub_category")}",  '', "#{mod}_sub_category"],	
		  ["{{#{mod}.item_category}}", "#{I18n.t("#{mod}_fields.fields.item_category")}",  '', "#{mod}_item_category"]
		]
	end

	def construct_category_field_placeholders mod
	 	c_field = current_account.send("#{mod}_fields").category_field
	 	n_fields = mod == :ticket ? :nested_ticket_fields : :nested_fields
      	nested_vals = []
      	c_field.send(n_fields).each { |nested_field|
        	name = nested_field.name
        	nested_vals << ["{{#{mod}.#{name}_def}}", "#{I18n.t("#{mod}_fields.fields.#{name}")}" , "#{mod.capitalize} #{nested_field.label}.", "#{mod}_#{name}"]
      	}

      	name = c_field.name
      	placeholders = ["{{#{mod}.#{name}_def}}", "#{I18n.t("#{mod}_fields.fields.#{name}")}", "#{mod.capitalize} #{c_field.label}.", "#{mod}_#{name}", { :nested => nested_vals }]
	    placeholders
	end

	def urgency_impact_placeholders
		[
			['{{ticket.urgency}}', "#{I18n.t('ticket_fields.fields.urgency')}",'', 'ticket_urgency'],
			['{{ticket.impact}}', "#{I18n.t('ticket_fields.fields.impact')}",'', 'ticket_impact']
		]
	end
end