module IntegrationServices::Services
	module GoogleCalendar
		class GoogleCalendarResource < IntegrationServices::GenericResource
			def user_cred
		      	@service.meta_data[:user_credential]
	        end

	        def app_data
	        	@service.installed_app
	        end
		end
	end
end
