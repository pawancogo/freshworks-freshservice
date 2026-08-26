module IntegrationServices::Services
  class OfficeCalendarService < IntegrationServices::Service

    def self.title
      "office_calendar".freeze
    end

    def receive_create
    	begin
        main_object = @payload[:object]
        @payload[:integrated_resource] = @payload[:integrated_resource] || main_object.integrated_resources.build({installed_application_id: installed_app.id})
    		event = operations_resource.create_event(@payload)
        remote_id = event['id']
  	    @payload[:integrated_resource].remote_integratable_id = remote_id
        user_id = @payload[:owner_id]
        @payload[:integrated_resource].config_data = {event_owner: user_id} 
        @payload[:integrated_resource].save!
        handle_success({:event => event})
      rescue => e
        @payload[:integrated_resource].destroy
    		handle_error(e)
    	end
    end

    def receive_update
    	begin
        if @payload[:integration_options][:dismiss_reminder]
          handle_success operations_resource.update_event(@payload, true)
        else
          handle_success operations_resource.update_event(@payload)
        end
    	rescue => e
    		handle_error(e, :update)
    	end
    end

    def receive_delete
    	begin
        if @payload[:integration_options].key?(:remote_id)
          remote_id = @payload[:integration_options][:remote_id]
        else
          remote_id = @payload[:integrated_resource].remote_integratable_id
        end
    		operations_resource.delete_event remote_id if remote_id
    	rescue => e
    		handle_error(e, :delete)
    	end
    end

    def receive_meeting_timings
      begin
        meeting_timings = operations_resource.meeting_timings @payload
        handle_success({:meeting_timings => meeting_timings})
      rescue => e 
        handle_error(e)
      end
    end

    def receive_fetch_meeting
      begin
        meeting = operations_resource.fetch_meeting @payload[:integrated_resource].remote_integratable_id
        handle_success({:meeting => meeting})
      rescue => e 
        handle_error(e)
      end
    end

   private
   	def operations_resource
   		@operations_resource = @operations_resource || IntegrationServices::Services::OfficeCalendar::OperationsResource.new(self)
   	end

    def handle_error e, action = nil
      if e.is_a?(RemoteError) && e.status_code == ("404".freeze)
        if action == :update
          receive_create if @payload[:end_time] >= Time.zone.now
        else
          @payload[:integrated_resource].destroy unless action == :delete
        end
      end
      @logger.debug("office_calendar_service error #{e.message}")
      NewRelic::Agent.notice_error(e)
      hash_data = {:error => true}
      hash_data[:error_message] = e.is_a?(RemoteError) ? e.message : I18n.t('integrations.office365.message.schedule_meeting_error')
      hash_data[:status] = e.status_code if e.is_a?(RemoteError)
      hash_data
    end

    def handle_success hash_data
      hash_data[:error] = false
      hash_data
    end
  end
end