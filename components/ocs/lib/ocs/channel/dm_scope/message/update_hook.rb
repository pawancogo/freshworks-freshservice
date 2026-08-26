# frozen_string_literal: true

module Ocs
  module Channel
    module DmScope
      module Message
        class UpdateHook
          attr_reader :params

          def initialize(params)
            @params = params
          end

          # update_dm_message
          def call
            send(@params[:channel_type])
          end

          private

          def channel_template_params
            {
              ticket_display_id: params[:ticket_display_id],
              user_email: performer.email,
              callback_meta: params.dig(:meta, :callback_meta),
              action_id: params[:action_id],
              performer_name: performer.name,
              channel_type: params[:channel_type],
              shift_name: params[:shift_name],
              notification_type: params[:notification_type],
              private_note_text: params[:private_note_text]
            }
          end

          def performer
            @_performer ||= Account.current.users.active(true).find_by(id: params[:performer_id])&.make_current
          end
        end
      end
    end
  end
end
