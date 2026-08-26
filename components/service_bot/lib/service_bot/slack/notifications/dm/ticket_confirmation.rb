# frozen_string_literal: true
module ServiceBot
  module Slack
    module Notifications
      module Dm
        class TicketConfirmation
          def initialize(params:)
            @params = params
            @workspace_id = @params.dig(:options, :workspace_id)
          end

          def call
            post_ticket_created_confirmation_message_in_dm
          end

          private

          def post_ticket_created_confirmation_message_in_dm
            ServiceBot::Actions::ConfirmationMessage.new(payload: confirmation_payload_dm).call
          end

          def confirmation_payload_dm
            { ticket_id: @params[:object_id], user_email: User.current.email, workspace_id: @workspace_id}
          end
        end
      end
    end
  end
end
