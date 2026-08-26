# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      class CreateMeetingService < BaseService
        include ::Communication::ZoomConstants
        include ::Communication::RtsEventSender
        def call

            error_item = validate_meetings_limits
            if error_item
              Rails.logger.error("[MeetingLimit] Validation failed: #{error_item.errors}")
              return CommunicationResponse.new(false, error_item, false, :unprocessable_entity)
            end

          response, status = http_call
          if status.eql?(:ok)
            Rails.logger.info('[Meeting] HTTP call successful, proceeding to create communication.')
            return create_communication
          else
            Rails.logger.error("[Meeting] HTTP call failed with status: #{status}. Response: #{response}")
            return CommunicationResponse.new(false, response, false, status)
          end
        end

        private

        def validate_meetings_limits
          channels = CommunicationChannel
                       .joins(:communication)
                       .where(is_deleted: false)
                       .where(communications: { object_id: params[:object_id], object_type: CommunicationMessage.object_types[:tickets] })

          errors = {}

          non_deleted_count = channels.count
          errors[:meetings_limit] = { message: "Cannot create more than #{ZOOM_NON_DELETED_MEETINGS_LIMIT} meetings for an MI.", code: MEETINGS_LIMIT_EXCEEDED_CODE } if non_deleted_count >= ZOOM_NON_DELETED_MEETINGS_LIMIT

          live_meeting_count = channels.where("JSON_EXTRACT(communication_channels.meta_info, '$.#{META_INFO_STATUS_KEY}') = ?", ZOOM_MEETING_STARTED_STATUS).count
          errors[:live_meetings_limit] = { message: "Cannot create a new meeting as you already have #{ZOOM_LIVE_MEETINGS_LIMIT} LIVE meetings for this MI.", code: LIVE_MEETINGS_LIMIT_EXCEEDED_CODE } if live_meeting_count >= ZOOM_LIVE_MEETINGS_LIMIT

          return unless errors.any?
          Rails.logger.error("[MeetingLimit] Meeting limit exceeded: #{errors}")
          return OpenStruct.new(errors: errors)
        end

        def create_communication
          if item.save
            ticket_id = item.object_id
            send_event_to_rts("#{COMM_RTS_CHANNEL_NAME}#{ticket_id}", "#{ZOOM_RTS_EVENT_TRACE_ID_PREFIX}#{ticket_id}_#{SecureRandom.hex(RANDOM_HEX_STRING_LENGTH)}", build_meeting_created_rts_message(ticket_id), ZOOM_RTS_EVENT_CONTEXT_TYPE)
            success_handler
          else
            failure_handler
          end
        end

        def build_meeting_created_rts_message(ticket_id)
          metadata = {
            status: 'created',
            actor_id: User.current.id
          }

          event_data = {
            event: ZOOM_RTS_EVENT_CREATE_TYPE,
            channel_type: ZOOM_CHANNEL_TYPE,
            module_type: TICKET_MODULE_TYPE,
            module_id: ticket_id.to_s,
            resource_type: MEETING_RESOURCE_TYPE,
            resource_id: meeting_details[:meeting_id].to_s,
            metadata: metadata
          }

          event_data
        end

        def item
          @_item ||= begin
            communication = Account.current.communications.tickets.build(communication_params)
            communication.communication_channels.build(communication_channel_params)
            communication
          end
        end

        def communication_params
          {
            object_id: ticket.display_id,
            sender_id: User.current.id,
            sender_email: User.current.email,
            workspace_id: ticket.workspace_id
          }
        end

        def communication_channel_params
          {
            channel_type: Communication::CommunicationChannel.channel_types[:zoom],
            meta_info: meeting_details,
            remote_integratable_id: meeting_details[:meeting_id]
          }
        end

        def meeting_details
          @_meeting_details ||= @response.body.slice(:meeting_id, :meeting_password, :join_url)
        end

        def view_name
          private_api? ? :zoom_create : :zoom_public
        end

        def blueprinter_options
          options = { view: view_name }
          options[:root] = :communication unless private_api?
          options[:channel_type] = ZOOM_CHANNEL_TYPE
          options
        end

        def success_handler
          json = CommunicationMessageBlueprint.render_as_hash(item, blueprinter_options)
          Communication::CommunicationResponse.new(true, json)
        end

        def failure_handler
          error = item.errors.messages
          Rails.logger.error("Error while creating communication object errors: #{error}")
          CommunicationResponse.new(false, item, false, :unprocessable_entity)
        end

        def url
          "#{SERVICE_BOT_CONFIG[:zoom][:host]}#{ENDPOINTS[:create_meeting] % { channel_id: channel_id }}"
        end

        def payload
          {
            host: User.current.email,
            meeting: {
              content: {
                type: MEETING_TYPE[:instant]
              }
            },
            metadata: {
              request_tag: params[:request_id]
            }
          }
        end

        def ticket
          @_ticket = Account.current.tickets.find_by(display_id: params[:object_id]) || raise(ActiveRecord::RecordNotFound)
        end

        def private_api?
          Current.private_api?
        end

        # NOTE: following sample can be used by FE for dev in local
        # def sample_response
        #   json = {
        #      "STATUS": "SUCCESS",
        #      "request_id": "2d50896a-dc65-45e6-bbde-517d454e0cb3",
        #      "meeting_id": "92483735456",
        #      "meeting_password": "password",
        #      "join_url":"https://freshworks.zoom.us/j/92483735456?pwd=bnlUYnBNWE1GeVZmN3EzZFlqTHlnQT09"
        #   }
        #   return json, :ok
        # end
      end
    end
  end
end
