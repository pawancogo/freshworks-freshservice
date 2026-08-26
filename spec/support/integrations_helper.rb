module IntegrationsHelper

	def create_installed_applications(options= {})
		application_id = Integrations::Application.find_by(name: options[:application_name]).id
		installed_application = FactoryBot.build(:installed_application, :configs => options[:configs],
		     								:account_id => options[:account_id],
		                  	:application_id => application_id)
		installed_application.save
		installed_application
	end
	
	def create_user_credentials(options = {})
		inst_app = create_installed_applications(options)
		user_credentials = FactoryBot.build(:integration_user_credential, :installed_application_id => inst_app.id,
	     								:user_id => options[:user_id], :auth_info => options[:auth_info],
	                  	:account_id => options[:account_id])
		user_credentials.save
		user_credentials
	end

	def create_application(options = {})
		application = FactoryBot.build(:application, :name => options[:name],
	     								:display_name => options[:display_name],:listing_order => options[:listing_order],
	     								:options => options[:options],:account_id => options[:account_id],
	     								:application_type => options[:application_type])
		application.save
		application
	end

	def create_integrated_resource(options = {})
		installed_app = Integrations::InstalledApplication.find(options[:installed_application_id])
		integrated_resource = FactoryBot.build(:integrated_resource,
												 installed_application_id: installed_app&.id,
												 remote_integratable_id: options[:remote_integratable_id],
												 local_integratable_id: options[:local_integratable_id],
												 local_integratable_type: options[:local_integratable_type],
												 account_id: options[:account_id],
												 config_data: options[:config_data])
		integrated_resource.save
		integrated_resource
	end

	def widget_params(now)
    	{	
    		"authenticity_token"=>"TSQNqx+CSrN7DbfaZABzIL8LdL8bDIv83vEtrtJknW8=",
   			"retainParams"=>"{\"widgetType\":\"popup\"}","commit"=>"Submitting..",
   			"widgetType"=>"popup","action"=>"create","controller"=>"widgets/feedback_widgets",
   			"helpdesk_ticket"=>{	
   				"email"=>"test@gamil.com", "subject"=>"New Ticket #{now}", 
    			"ticket_body_attributes"=>{"description_html"=>"<p>test desc</p>\r\n"}, "source"=>"5"
    		},
			"meta"=>{	
				"user_agent"=>"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_9_3) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/43.0.2357.124 Safari/537.36",
     			"referrer"=>"http://localhost:3000/admin/widget_config"
     		}
   		} 
  end


end

