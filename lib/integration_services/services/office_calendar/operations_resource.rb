module IntegrationServices::Services
	module OfficeCalendar
		class OperationsResource < OfficeCalendarResource

			def create_event payload
				url ="#{server_url}/events"
				body = build_http_body(payload)
				response = http_post(url,body.to_json)
				response = process_response(response, 201, &extract_body)
			end

			def update_event payload, dismiss_reminder = false
				url = "#{server_url}/events/#{payload[:integrated_resource].remote_integratable_id}"
				body = build_http_body payload, dismiss_reminder
				response = http_patch(url, body.to_json)
				response = process_response(response, 200, &extract_body)
			end

			def delete_event remote_integratable_id
				url = "#{server_url}/events/#{remote_integratable_id}"
				response = http_delete(url)
				response = process_response(response, 204, &extract_body)
			end

			def meeting_timings payload
				url = "#{server_url}/findMeetingTimes"
				body = build_find_meetings_body payload
				prefered_time_zone time_zone(Time.zone.name)
				response = http_post(url,body.to_json)
				response = process_response(response, 200, &extract_body)
			end

			def fetch_meeting calendar_event_id
				url = "#{server_url}/events/#{calendar_event_id}"
				prefered_time_zone time_zone(Time.zone.name)
				response = http_get(url)
				response = process_response(response, 200, &extract_body)
			end

		  private
		  	def extract_body
		  		lambda { |resp| resp }
		  	end

		  	def time_format time
      			time.strftime("%Y-%m-%dT%H:%M:%S")
    		end

    		def time_zone zone_name
    			MICROSOFT_TIME_ZONE[ActiveSupport::TimeZone::MAPPING[zone_name]]
       		end

    		def build_http_body payload, dismiss_reminder = false
    			description_html = "<div>#{payload[:description]}</div><br/>"
    			description_html << "<div>Url: <a href=#{payload[:url]}>#{payload[:url]}</a></div>" unless payload[:type].eql?("cab_meeting".freeze)
          body = {
            subject: payload[:subject],
            body: {
              contentType: "HTML",
              content: description_html
            },
            start: {
              dateTime: time_format(payload[:start_time]),
              timeZone: time_zone(payload[:time_zone])
            },
            end: {
              dateTime: time_format(payload[:end_time]),
              timeZone: time_zone(payload[:time_zone])
            }
          }
					body[:attendees] = [{ emailAddress: { address: payload[:attendee] }, type: 'Required' }] if payload[:attendee] && !payload[:type].eql?('cab_meeting'.freeze)
					body[:attendees] = payload[:attendee].uniq.each_with_object([]) { |email, arr| arr.push({ emailAddress: { address: email}, type: 'Required' }) } if payload[:attendee] && payload[:type].eql?('cab_meeting'.freeze)
					body[:reminderMinutesBeforeStart] = payload[:reminder] || "15" if !dismiss_reminder
					body[:isReminderOn] = (dismiss_reminder || payload[:reminder] == 0) ? false : true
					body
    		end

    		def build_find_meetings_body payload   	
          body = {
            timeConstraint: {
              timeslots: [
                {
                  start: {
                    dateTime: time_format(payload[:start_date_time]),
                    timeZone: time_zone(payload[:time_zone])
                  },
                  end: {
                    dateTime: time_format(payload[:end_date_time]),
                    timeZone: time_zone(payload[:time_zone])
                  }
                }
              ]
            },
            maxCandidates: 32
          }
					body[:attendees] = [{type: "Required", emailAddress: { address: payload[:requester]}}] if !payload[:msp_enabled]
					body
    		end
		end
	end
end