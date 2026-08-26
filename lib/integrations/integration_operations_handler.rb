module Integrations
  class IntegrationOperationsHandler

    include Rails.application.routes.url_helpers

    APPS = Integrations::Constants::APP_NAMES
    OFFICE365_DATE_FORMAT = '%Y-%m-%dT%H:%M:%S%Z'
      
    def slack options
      operation_event = options[:operation_event]
      act_hash = options[:act_hash].symbolize_keys
      service_class = IntegrationServices::Service.get_service_class("slack_v2".freeze) 
      installed_app = load_installed_app(APPS[:slack_v2])
      if operation_event.present? && installed_app.present? && service_class.present?
        if operation_event == "execute_rule".freeze # Freshdesk To Slack
          triggered_event = options[:triggered_event]
          act_obj = options[:act_on_class].constantize.find(options[:act_on_id])
          payload = { :act_on_object => act_obj, :act_hash => act_hash, :triggered_event => triggered_event }
          service_obj = service_class.new(installed_app, payload)
          service_obj.receive("push_to_slack".freeze)
        elsif operation_event == "create_ticket".freeze # Slack to Freshdesk
          payload = { :act_hash => act_hash }
          service_obj = service_class.new(installed_app, payload)
          service_obj.receive("slash_command".freeze)
        end
      end
    end

    def office_calendar options
      action = options[:action]
      cab_meeting = options[:payload]['type'].eql?("cab_meeting".freeze)
      installed_app = load_installed_app(APPS[:office365])
      service_class = IntegrationServices::Service.get_service_class("office_calendar".freeze)
      integrated_resource = Integrations::IntegratedResource.find_by(id: options[:resource_id])
      event_owner = integrated_resource.config_data[:event_owner]
      @payload = cab_meeting ? build_office_cab_meeting_payload(options) : build_office_payload(options)
      user_id = options[:owner_id]
      @payload.merge!(integrated_resource: integrated_resource, object: options[:object], owner_id: options[:owner_id], integration_options: options[:integration_options].symbolize_keys, time_zone: options[:payload_time_zone])
      if action == 'create'
        @payload[:integration_options][:remote_id] = integrated_resource.remote_integratable_id
        if cab_meeting
          perform_operation(installed_app, user_id, service_class, action) 
        else 
          perform_operation(installed_app, user_id, service_class, action) if !options[:completed] && @payload[:end_time] >= Time.now.utc.to_datetime
          integrated_resource.destroy if !cab_meeting && options[:completed] || @payload[:end_time] < Time.now.utc.to_datetime
        end
        perform_operation(installed_app, event_owner, service_class, "delete".freeze) if @payload[:integration_options].key?(:previous_owner_id)
      elsif action == 'update'
        user = event_owner
        perform_operation(installed_app, user, service_class, action) if event_owner == user_id || cab_meeting
      else
        perform_operation(installed_app, event_owner, service_class, action)
        integrated_resource.destroy
      end
    end

    def google_calendar options
      action = options[:action]
      installed_app = load_installed_app(APPS[:google_calendar])
      service_class = IntegrationServices::Service.get_service_class("google_calendar".freeze)
      integrated_resource = Integrations::IntegratedResource.find_by(id: options[:resource_id])
      @payload = options.merge!({integrated_resource: integrated_resource})
      perform_operation(installed_app, nil, service_class, action)
    end

    private
      def load_installed_app(app_name)
        Account.current.installed_app_data(app_name)
      end

      def get_user_credential installed_app, agent_id=nil
        agent = User.find_by(id: agent_id) if agent_id
        if agent
          agent.user_credentials.find_by(installed_application_id: installed_app.id)
        else
          installed_app.user_credentials.first unless installed_app.office_365_app?
        end
      end

      def perform_operation installed_app, agent_id, service_class, action
        user_credential = get_user_credential installed_app, agent_id
        if user_credential
          service_obj = service_class.new(installed_app, @payload, {:user_credential => user_credential})
          service_obj.receive(action)
        else
          @payload[:integrated_resource].destroy unless action == "delete".freeze
        end
      end

      def build_office_payload(obj)
        payload = {
          subject: obj[:payload]['subject'],
          start_time: DateTime.strptime(obj[:payload]['start_time'], OFFICE365_DATE_FORMAT),
          end_time: DateTime.strptime(obj[:payload]['end_time'], OFFICE365_DATE_FORMAT),
          description: obj[:payload]['description'],
          reminder: obj[:payload]['reminder'],
          url: obj[:payload]['url']
        }
        payload
      end

      def build_office_cab_meeting_payload(obj)
        payload = {
          type: obj[:payload]['type'],
          start_time: DateTime.strptime(obj[:payload]['start_time'], OFFICE365_DATE_FORMAT),
          end_time: DateTime.strptime(obj[:payload]['end_time'], OFFICE365_DATE_FORMAT),
          attendee: obj[:payload]['attendee'],
          subject: obj[:payload]['subject'],
          description: obj[:payload]['description'],
          resource_id: obj['resource_id']
        }
        payload
      end
  end
end
