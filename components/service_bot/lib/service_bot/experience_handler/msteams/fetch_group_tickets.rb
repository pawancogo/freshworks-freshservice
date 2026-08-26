# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      class FetchGroupTickets
        include ServiceBot::ExperienceHandler::Msteams::PayloadHelper

        def initialize(params:)
          @params = params
        end

        def call
          ServiceBot::Msteams::FetchGroupTickets.new(params: @params.merge(channel_context: channel_context)).call
        end

        private

        def channel_context
          {
            event_type: payload_value[:event_type],
            scope: channel_id.present? ? 'GROUP' : 'DM',
            channel_type: @params[:channel_type],
            channel_id: @params[:client][:channel_id],
            user_email: email_id,
            group_id: channel_id,
            channel_thread_id: realm_thread_id
          }
        end
      end
    end
  end
end
