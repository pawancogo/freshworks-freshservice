# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module StaticActions
        class Group
          class RaiseTicket
            def initialize(params:)
              @params = params
            end

            def call
              conv_summary_from_freddy
              post_ticket_creation_message_in_channel
            end

            private

            def post_ticket_creation_message_in_channel
              ServiceBot::Actions::PostMessage.new(payload: raise_a_ticket_payload).call
            end

            def conv_summary_from_freddy
              ServiceBot::Freddy::ConvSummary.new(params: @params).call
            end

            def raise_a_ticket_payload
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :gchat_static_raise_a_ticket,
                template_params: template_params
              ).channel_payload
            end

            def template_params
              {
                raise_ticket_portal_url: ServiceBot::Gchat::RaiseTicketPortalUrl.build(
                  user: User.current,
                  query_text: @params[:query_text],
                  trace_id: trace_id,
                  conversation_id: @params[:conversation_id],
                  is_helpful: false
                ),
                parent_thread_id: parent_thread_id,
                group_id: @params[:channel_context][:group_id],
                channel_unique_id: @params[:channel_context][:channel_unique_id],
                trace_id: trace_id,
                query_text: @params[:query_text][0..500],
                conversation_id: @params[:conversation_id]
              }
            end

            def parent_thread_id
              @params[:channel_context][:channel_thread_id] || @params[:channel_context][:channel_message_id]
            end

            def trace_id
              @params[:message_id]
            end
          end
        end
      end
    end
  end
end
