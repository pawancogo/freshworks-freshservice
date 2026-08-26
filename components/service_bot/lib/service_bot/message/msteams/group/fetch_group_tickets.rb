# frozen_string_literal: true

module ServiceBot
  module Message
    module Msteams
      module Group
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
              event_type:  @params[:event].downcase,
              scope:  @params[:group_id].present? ? 'GROUP' : 'DM',
              channel_type: @params[:channel_type],
              channel_id: @params[:client][:channel_id],
              user_email: email_id,
              group_id: @params[:group_id],
              channel_thread_id:  @params[:channel_thread_id]
            }
          end
        end
      end
    end
  end
end
