module IntegrationServices::Services
	class GoogleCalendarService < IntegrationServices::Service

		def self.title
		  "google_calendar".freeze
		end

		def receive_create
			begin
				event = operations_resource.create_event(@payload)
				@payload[:integrated_resource][:remote_integratable_id] = event["id"]
				@payload[:integrated_resource].save!
				handle_success({:event_data => event})
			rescue => e
				@payload[:integrated_resource].destroy
				handle_error(e, "create".freeze)
			end
		end

		def receive_update
			begin
				event = operations_resource.update_event(@payload)
				handle_success({:event_data => event})
			rescue => e
				handle_error(e, "update".freeze)
			end
		end

		def receive_delete
			begin
				event = operations_resource.delete_event(@payload)
				@payload[:integrated_resource].destroy
				handle_success({:event_data => event})
			rescue => e
				handle_error(e, "delete".freeze)
			end
		end

		private

		def operations_resource
	   		@operations_resource = @operations_resource || IntegrationServices::Services::GoogleCalendar::OperationsResource.new(self)
	   	end

		def handle_error error, action
			NewRelic::Agent.notice_error(error, {:event => action})
			hash_data = {}
			hash_data[:error] = true
			hash_data[:error_message] = error.message
			hash_data
		end

		def handle_success hash_data
	      hash_data[:error] = false
	      hash_data
	    end
	end
end