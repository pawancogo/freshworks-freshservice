# frozen_string_literal: true
# meeting started and ended events are captured here
module Communication
  module Channels
    module Zoom
      module EventHandlers
        class MeetingEvents
          include ZoomConstants
          include ::Communication::RtsEventSender

          EVENT_TYPES = {
            'MEETING_STARTED' => :started,
            'MEETING_ENDED' => :ended
          }

          private_constant :EVENT_TYPES

          def initialize(params:, application:)
            @params = params.deep_symbolize_keys
          end

          def call
            Rails.logger.info("[EventReceivedFromCollab] Received event from collab team with params: #{params.inspect}")
            return unless valid_request?
            if update_meeting_status
              ticket_id = communication_obj.communication.object_id
              send_event_to_rts("#{COMM_RTS_CHANNEL_NAME}#{ticket_id}", "#{ZOOM_RTS_EVENT_TRACE_ID_PREFIX}#{ticket_id}_#{SecureRandom.hex(RANDOM_HEX_STRING_LENGTH)}", build_meeting_updated_rts_message(ticket_id), ZOOM_RTS_EVENT_CONTEXT_TYPE)
            else
              Rails.logger.error("[MeetingStatusUpdate] Failed to update meeting status for communication_obj ID: #{communication_obj.id}. RTS Event not sent.")
            end
          end

          private

          attr_reader :params, :installed_app

          def valid_request?
            input_meeting_id && meeting_event.present? && communication_obj
          end

          def build_meeting_updated_rts_message(ticket_id)
            status = (params[:event] == MEETING_STARTED_EVENT_TYPE) ? ZOOM_MEETING_STARTED_STATUS : ZOOM_MEETING_ENDED_STATUS

            metadata = {
              status: status,
              actor_id: user_id
            }

            event_data = {
              event: ZOOM_RTS_EVENT_UPDATE_TYPE,
              channel_type: ZOOM_CHANNEL_TYPE,
              module_type: TICKET_MODULE_TYPE,
              module_id: ticket_id.to_s,
              resource_type: MEETING_RESOURCE_TYPE,
              resource_id: input_meeting_id.to_s,
              metadata: metadata
            }

            event_data
          end

          def update_meeting_status
            expected_status = meeting_event # :started or :ended
            current_status = communication_obj.meta_info['status']

            if current_status == expected_status.to_s
              Rails.logger.info("[MeetingStatusUpdate] Status already set to #{current_status}. Skipping update.")
              return false
            end

            # Update status
            communication_obj.meta_info['status'] = expected_status

            # Update timestamp based on event type
            if params[:event] == MEETING_STARTED_EVENT_TYPE
              update_timestamp_if_needed('start_time')
            elsif params[:event] == MEETING_ENDED_EVENT_TYPE
              update_timestamp_if_needed('end_time')
            end

            communication_obj.save
          end

          def update_timestamp_if_needed(timestamp_key)
            return if communication_obj.meta_info.key?(timestamp_key)

            content_key = timestamp_key.sub('_time', '')
            timestamp = params.dig(:meeting, :content, "#{content_key}_time".to_sym)

            communication_obj.meta_info[timestamp_key] = convert_timestamp_to_iso8601(timestamp) if timestamp.present?
          end

          def convert_timestamp_to_iso8601(timestamp)
            # Convert milliseconds timestamp to seconds and then to ISO8601 format
            Time.at(timestamp.to_i / 1000).iso8601
          end

          def communication_obj
              @_communication_obj ||= Account.current.communication_channels.includes(:communication).find_by(remote_integratable_id: input_meeting_id)
          end

          def input_meeting_id
            params.dig(:meeting, :content, :meeting_id)
          end

          def meeting_event
            @_meeting_event ||= EVENT_TYPES[params[:event]]
          end

          def user_id
            user_email = params.dig(:meeting, :content, :host)
            user = Account.current.users.find_by(email: user_email)
            user ? user.id : nil
          end
        end
      end
    end
  end
end
