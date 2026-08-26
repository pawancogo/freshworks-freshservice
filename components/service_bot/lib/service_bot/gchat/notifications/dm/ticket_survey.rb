# frozen_string_literal: true
module ServiceBot
  module Gchat
    module Notifications
      module Dm
        class TicketSurvey
          include ServiceBot::Gchat::Notifications::Dm::NotificationsHelper

          def initialize(params:)
            @params = params
          end

          def call
            send_survey_notification
          end

          private

          def send_survey_notification
            ServiceBot::Actions::PostMessage.new(payload: survey_payload).call
          end

          def survey_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: survey_context,
              template: :gchat_ticket_survey,
              template_params: @params[:options]
            ).dm_payload
          end

          def survey_context
            ctx = channel_context
            ctx.merge!(dm_thread_id).merge!(ticket_reference_id) if dm_thread_support?
            ctx
          end

          def ticket
            @_ticket ||= Account.current.tickets.find_by(id: @params[:object_id])
          end

          def channel_context
            {
              user_email: User.current.email,
              channel_type: 'GCHAT'
            }
          end
        end
      end
    end
  end
end
