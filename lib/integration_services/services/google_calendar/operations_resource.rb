require 'google/api_client'
module IntegrationServices::Services
	module GoogleCalendar
		class OperationsResource < IntegrationServices::GenericResource

			include Integrations::OauthHelper

			def initialize options
				super
				@client = ::Google::APIClient.new(
					:application_name => 'Freshservice calendar',
					:application_version => '0.0.0.1'
			    )
			    @client.user_agent = @client.user_agent.sub("\n","")
				@directory = @client.discovered_api('calendar','v3')
				user_credential = @service.meta_data[:user_credential]
				@refresh_token = user_credential.auth_info['refresh_token']
				@auth_info_email = user_credential.auth_info['email']
				@key = Redis::RedisKeys::INTEGRATIONS_AUTH_TOKEN % {:account_id => user_credential[:account_id], :installed_app_id => user_credential[:installed_application_id], :user_id => user_credential[:user_id]}
				@client.authorization.access_token = get_calendar_token || set_calendar_token
			end

			def create_event payload
				result = @client.execute(
					api_method: @directory.events.insert,
					parameters: { 'calendarId' => @auth_info_email, 'sendNotifications' => true},
					body_object: event_params(payload)
					)
				response = JSON.parse(result.response.body)
			end

			def update_event payload
				result = @client.execute(
		            :api_method => @directory.events.get,
		            :parameters => { 'calendarId' => @auth_info_email, 'eventId' => payload[:integrated_resource][:remote_integratable_id], 'fields' => 'sequence'.freeze }
		          )
		        sequence = JSON.parse(result.response.body)['sequence'].to_i + 1
		        result = @client.execute(
		        api_method: @directory.events.update,
		        parameters: { 'calendarId' => @auth_info_email, 'eventId' => payload[:integrated_resource][:remote_integratable_id], 'sendNotifications' => true},
		        body_object: event_params(payload, sequence))
		        response = JSON.parse(result.response.body)
			end

			def delete_event payload
				result = @client.execute(
			        api_method: @directory.events.delete,
			        parameters: { 'calendarId' => @auth_info_email, 'eventId' => payload[:integrated_resource][:remote_integratable_id], 'sendNotifications' => true})
				response = JSON.parse(result.response.body)
			end

			private

			def event_params(payload, sequence = nil)
				{
					start: {dateTime: payload[:start_date]},
					end: {dateTime: payload[:end_date]},
					attendees: payload[:attendee],
					summary: payload[:title],
					description: payload[:description],
					sequence: sequence
				}
			end

			def get_calendar_token
				BaseRedis.get_key(@key)
			end

			def set_calendar_token
				val = get_oauth2_access_token('google_calendar'.freeze, @refresh_token, '').token
				BaseRedis.set_key_and_expiry(@key, val, 3540)  # expire token after 59 minutes   
				val
			end

		end
	end
end
