# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module V2
        module StaticActions
          class ShowAgentOptions
            include ServiceBot::Message::PayloadTypeResolver
            def initialize(params:, status:)
              @params = params
              @status = status
            end

            def call
              post_agent_options_to_channels
            end

            private

            def post_agent_options_to_channels
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end

            def payload
              if Account.current.mee_msteams_streaming?
                dm_or_streaming_payload(template: :agent_ticket_options, template_params: { query_info: @status, event_type: @params[:channel_context][:event_type] })
              else
                ServiceBot::Actions::MessagePayloadFactory.new(
                  template: :agent_ticket_options,
                  template_params: { query_info: @status, event_type: @params[:channel_context][:event_type] },
                  context: @params[:channel_context]
                ).teams_dm_payload
              end
            end
          end
        end
      end
    end
  end
end
