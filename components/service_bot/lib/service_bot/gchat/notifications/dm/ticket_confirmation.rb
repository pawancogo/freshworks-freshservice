# frozen_string_literal: true
module ServiceBot
  module Gchat
    module Notifications
      module Dm
        class TicketConfirmation
          def initialize(params:)
            @params = params
          end

          def call
            post_ticket_created_confirmation_message_in_dm
          end

          private

          def post_ticket_created_confirmation_message_in_dm
            ServiceBot::Gchat::ConfirmationMessage.new(payload: confirmation_payload_dm).call
          end

          def confirmation_payload_dm
            { ticket_id: @params[:object_id], user_email: User.current.email }
          end
        end
      end
    end
  end
end
